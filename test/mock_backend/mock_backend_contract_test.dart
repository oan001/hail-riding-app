import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hail_riding/core/config/app_config.dart';
import 'package:hail_riding/core/domain/geo_point.dart';
import 'package:hail_riding/core/domain/ride_category.dart';
import 'package:hail_riding/core/errors/app_exception.dart';
import 'package:hail_riding/core/network/api_client.dart';
import 'package:hail_riding/core/network/dio_factory.dart';
import 'package:hail_riding/core/storage/token_storage.dart';
import 'package:hail_riding/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:hail_riding/features/booking/data/repositories/booking_repository_impl.dart';
import 'package:hail_riding/features/booking/domain/usecases/booking_usecases.dart';
import 'package:hail_riding/features/ride/data/datasources/ride_remote_data_source.dart';
import 'package:hail_riding/features/ride/data/realtime/ride_socket_client.dart';
import 'package:hail_riding/features/ride/data/repositories/ride_repository_impl.dart';
import 'package:hail_riding/features/ride/domain/entities/ride_realtime_event.dart';
import 'package:hail_riding/features/ride/domain/entities/ride_status.dart';
import 'package:hail_riding/mock_backend/mock_http_adapter.dart';
import 'package:hail_riding/mock_backend/mock_ride_server.dart';
import 'package:hail_riding/mock_backend/mock_socket_transport.dart';

import '../helpers/fakes.dart';

/// Exercises the real Dio stack, repositories and socket client against the
/// in-process mock backend.
void main() {
  late MockRideServer server;
  late RideRepositoryImpl rides;
  late BookingRepositoryImpl booking;
  late AuthRepositoryImpl auth;
  late TokenStorage tokens;

  setUp(() async {
    server = MockRideServer(autoSimulate: false)
      ..settings.latency = Duration.zero;
    tokens = InMemoryTokenStorage();
    late AuthRepositoryImpl authRef;
    final Dio dio = createDio(
      config: const AppConfig(
        environment: AppEnvironment.mock,
        apiBaseUrl: 'https://mock.test',
        socketUrl: 'wss://mock.test/ws',
        maxRetries: 2,
      ),
      readToken: () => tokens.read(),
      refreshToken: () => authRef.refreshSession(),
      adapter: MockHttpClientAdapter(server),
    );
    final api = ApiClient(dio);
    auth = authRef = AuthRepositoryImpl(api: api, storage: tokens, deviceId: 'device');
    await auth.ensureSession();
    rides = RideRepositoryImpl(RideRemoteDataSource(api));
    booking = BookingRepositoryImpl(api);
  });

  tearDown(() => server.dispose());

  Future<String> createRide({String key = 'key-1'}) async => (await rides.requestRide(
        pickup: pickupPlace,
        dropoff: dropoffPlace,
        category: RideCategory.economy,
        idempotencyKey: key,
      ))
          .id;

  test('estimate returns a priced option for every category', () async {
    final estimates = await booking.estimateFares(
      pickup: pickupPlace.location,
      dropoff: dropoffPlace.location,
    );

    expect(estimates.map((e) => e.category), RideCategory.values);
    expect(estimates.every((e) => e.fare.total > 0), isTrue);
  });

  test('replaying a booking with the same idempotency key creates one ride', () async {
    final first = await createRide();
    final second = await createRide();

    expect(second, first);
    expect(server.rides, hasLength(1));
  });

  test('a second booking while a ride is active returns the active ride', () async {
    final first = await createRide();

    final ride = await RequestRide(rides)(
      pickup: pickupPlace,
      dropoff: dropoffPlace,
      category: RideCategory.comfort,
      idempotencyKey: 'another-key',
    );

    expect(ride.id, first);
    expect(server.rides, hasLength(1));
  });

  test('cancelling a completed ride is rejected with a conflict', () async {
    final id = await createRide();
    server
      ..startSearching(id)
      ..assignDriver(id)
      ..setStatus(id, RideStatus.inProgress, 'ride_started')
      ..completeRide(id);

    await expectLater(
      rides.cancelRide(id, idempotencyKey: 'c1'),
      throwsA(isA<ConflictException>()
          .having((e) => e.code, 'code', 'ride_already_completed')),
    );
    expect((await rides.getRide(id)).status, RideStatus.completed);
  });

  test('cancel is idempotent', () async {
    final id = await createRide();

    final first = await rides.cancelRide(id, idempotencyKey: 'c1');
    final again = await rides.cancelRide(id, idempotencyKey: 'c1');

    expect(first.status, RideStatus.cancelled);
    expect(again.version, first.version);
  });

  test('an expired session is refreshed transparently', () async {
    final id = await createRide();
    final oldToken = await tokens.read();
    server.expireTokens();

    final ride = await rides.getRide(id);

    expect(ride.id, id);
    expect(await tokens.read(), isNot(oldToken));
  });

  test('a malformed response surfaces as UnexpectedResponseException', () async {
    final id = await createRide();
    server.settings.malformedNextResponse = true;

    await expectLater(rides.getRide(id), throwsA(isA<UnexpectedResponseException>()));
    expect((await rides.getRide(id)).id, id);
  });

  test('transient 503s are retried for idempotent bookings', () async {
    server.settings.failNextRequests = 2;
    expect(await createRide(), isNotEmpty);
    expect(server.rides, hasLength(1));
  });

  test('socket client streams snapshots and driver locations', () async {
    final id = await createRide();
    final client = RideSocketClient(
      transport: MockSocketTransport(server, handshakeDelay: Duration.zero),
      url: Uri.parse('wss://mock.test/ws'),
      token: () => tokens.read(),
    );
    final events = <RideRealtimeEvent>[];
    final sub = client.events.listen(events.add);

    await client.track(id);
    await pumpEventQueue();
    server
      ..startSearching(id)
      ..assignDriver(id)
      ..moveDriver(id, const GeoPoint(24.85, 67.03));
    await pumpEventQueue();

    expect(client.currentStatus, RealtimeConnectionStatus.connected);
    final updates = events.whereType<RideUpdatedEvent>().map((e) => e.event);
    expect(updates, containsAllInOrder(['snapshot', 'searching', 'driver_assigned']));
    expect(events.whereType<DriverLocationEvent>().single.sequence, 1);

    await sub.cancel();
    await client.dispose();
  });
}
