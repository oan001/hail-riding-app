import 'package:flutter_test/flutter_test.dart';
import 'package:hail_riding/core/domain/geo_point.dart';
import 'package:hail_riding/core/errors/app_exception.dart';
import 'package:hail_riding/features/ride/domain/entities/ride.dart';
import 'package:hail_riding/features/ride/domain/entities/ride_realtime_event.dart';
import 'package:hail_riding/features/ride/domain/entities/ride_status.dart';
import 'package:hail_riding/features/ride/domain/usecases/ride_usecases.dart';
import 'package:hail_riding/features/ride/presentation/bloc/active_ride_bloc.dart';

import '../../helpers/fakes.dart';

void main() {
  late FakeTrackingRepository tracking;
  late FakeRideRepository rides;
  late FakeActiveRideStore store;
  late DateTime now;
  late ActiveRideBloc bloc;

  setUp(() {
    tracking = FakeTrackingRepository();
    rides = FakeRideRepository();
    store = FakeActiveRideStore();
    now = DateTime.utc(2026, 1, 1, 12);
    bloc = ActiveRideBloc(
      tracking: tracking,
      getRide: GetRide(rides),
      cancelRide: CancelRide(rides),
      store: store,
      watchdogInterval: const Duration(hours: 1),
      clock: () => now,
    );
  });

  tearDown(() => bloc.close());

  Future<void> start(Ride ride) async {
    bloc.add(ActiveRideStarted(ride));
    await pumpEventQueue();
  }

  Future<void> push(Ride ride, [String event = 'ride.updated']) async {
    tracking.emit(RideUpdatedEvent(event: event, ride: ride));
    await pumpEventQueue();
  }

  Future<void> location(int sequence, GeoPoint point) async {
    tracking.emit(DriverLocationEvent(rideId: 'ride_1', location: point, sequence: sequence));
    await pumpEventQueue();
  }

  group('lifecycle', () {
    test('starting a ride persists it and subscribes to updates', () async {
      await start(buildRide());

      expect(store.value, 'ride_1');
      expect(tracking.tracked, ['ride_1']);
      expect(bloc.state.hasActiveRide, isTrue);
    });

    test('follows the status through to completion and stops tracking', () async {
      await start(buildRide());
      await push(buildRide(version: 2, status: RideStatus.searching));
      await push(buildRide(version: 3, status: RideStatus.driverAssigned, driver: testDriver));
      await push(buildRide(version: 4, status: RideStatus.inProgress, driver: testDriver));
      expect(bloc.state.ride?.status, RideStatus.inProgress);

      await push(buildRide(
        version: 5,
        status: RideStatus.completed,
        driver: testDriver,
        finalFare: testFare,
      ));

      expect(bloc.state.ride?.status, RideStatus.completed);
      expect(tracking.stopCalls, 1);
      expect(store.value, isNull);
    });

    test('ignores stale or duplicate snapshots', () async {
      await start(buildRide());
      await push(buildRide(version: 3, status: RideStatus.driverAssigned, driver: testDriver));
      await push(buildRide(version: 2, status: RideStatus.searching));
      await push(buildRide(version: 3, status: RideStatus.searching));

      expect(bloc.state.ride?.status, RideStatus.driverAssigned);
      expect(bloc.state.ride?.version, 3);
    });

    test('ignores updates for other rides', () async {
      await start(buildRide());
      await push(buildRide(id: 'other', version: 9, status: RideStatus.completed));

      expect(bloc.state.ride?.status, RideStatus.requested);
    });

    test('a completed ride never goes back to an active state', () async {
      await start(buildRide(status: RideStatus.inProgress, driver: testDriver));
      await push(buildRide(version: 2, status: RideStatus.completed, driver: testDriver));
      await push(buildRide(version: 3, status: RideStatus.inProgress, driver: testDriver));

      expect(bloc.state.ride?.status, RideStatus.completed);
    });

    test('an impossible jump triggers a REST resync', () async {
      await start(buildRide(status: RideStatus.inProgress, driver: testDriver));
      rides.onGet = (id) async => buildRide(
            id: id,
            version: 9,
            status: RideStatus.completed,
            driver: testDriver,
          );

      await push(buildRide(version: 5, status: RideStatus.searching));

      expect(rides.getCalls, 1);
      expect(bloc.state.ride?.status, RideStatus.completed);
    });

    test('driver cancelling after accepting returns to searching with a notice', () async {
      await start(buildRide(status: RideStatus.driverAssigned, driver: testDriver));
      await push(buildRide(version: 2, status: RideStatus.searching));

      expect(bloc.state.ride?.status, RideStatus.searching);
      expect(bloc.state.ride?.driver, isNull);
      expect(bloc.state.notice?.isError, isTrue);
      expect(bloc.state.notice?.message, contains('driver cancelled'));
      expect(bloc.state.hasActiveRide, isTrue);
    });
  });

  group('driver location', () {
    test('applies locations in sequence and drops out-of-order ones', () async {
      await start(buildRide(status: RideStatus.driverArriving, driver: testDriver));
      const a = GeoPoint(24.80, 67.00);
      const b = GeoPoint(24.81, 67.01);

      await location(2, b);
      await location(1, a);

      expect(bloc.state.ride?.driverLocation, b);
    });

    test('flags a stale location, refreshes, and clears when updates resume', () async {
      await start(buildRide(status: RideStatus.driverArriving, driver: testDriver));
      rides.onGet = (id) async =>
          buildRide(id: id, status: RideStatus.driverArriving, driver: testDriver);

      now = now.add(const Duration(seconds: 11));
      bloc.add(const ActiveRideLocationWatchdogTicked());
      await pumpEventQueue();

      expect(bloc.state.isDriverLocationStale, isTrue);
      expect(rides.getCalls, 1);

      await location(1, const GeoPoint(24.82, 67.02));
      expect(bloc.state.isDriverLocationStale, isFalse);
    });

    test('does not expect movement while the driver waits at pickup', () async {
      await start(buildRide(status: RideStatus.driverArrived, driver: testDriver));

      now = now.add(const Duration(minutes: 5));
      bloc.add(const ActiveRideLocationWatchdogTicked());
      await pumpEventQueue();

      expect(bloc.state.isDriverLocationStale, isFalse);
      expect(rides.getCalls, 0);
    });
  });

  group('cancellation', () {
    test('cancels an active ride and clears it', () async {
      await start(buildRide(status: RideStatus.searching));
      rides.onCancel = (id, _) async => buildRide(
            id: id,
            version: 2,
            status: RideStatus.cancelled,
            cancellationReason: CancellationReason.riderCancelled,
          );

      bloc
        ..add(const ActiveRideCancelRequested())
        ..add(const ActiveRideCancelRequested());
      await pumpEventQueue();

      expect(rides.cancelKeys, hasLength(1));
      expect(bloc.state.ride, isNull);
      expect(bloc.state.notice?.message, 'Your ride has been cancelled.');
      expect(tracking.stopCalls, 1);
      expect(store.value, isNull);
    });

    test('a completed ride cannot be cancelled and no request is sent', () async {
      await start(buildRide(status: RideStatus.inProgress, driver: testDriver));
      await push(buildRide(version: 2, status: RideStatus.completed, driver: testDriver));

      bloc.add(const ActiveRideCancelRequested());
      await pumpEventQueue();

      expect(rides.cancelKeys, isEmpty);
      expect(bloc.state.ride?.status, RideStatus.completed);
      expect(bloc.state.notice?.message, contains('already completed'));
    });

    test('a server conflict shows the reason and refreshes the ride', () async {
      await start(buildRide(status: RideStatus.driverArrived, driver: testDriver));
      rides.onCancel = (_, _) async => throw const ConflictException(
            code: 'ride_in_progress',
            message: 'Your trip has already started.',
          );
      rides.onGet = (id) async => buildRide(
              id: id,
              version: 4,
              status: RideStatus.inProgress,
              driver: testDriver,
            );

      bloc.add(const ActiveRideCancelRequested());
      await pumpEventQueue();

      expect(bloc.state.isCancelling, isFalse);
      expect(bloc.state.notice?.message, 'Your trip has already started.');
      expect(bloc.state.ride?.status, RideStatus.inProgress);
    });

    test('a failed cancel can be retried with the same key', () async {
      await start(buildRide(status: RideStatus.searching));
      var attempts = 0;
      rides.onCancel = (id, _) async {
        if (attempts++ == 0) throw const RequestTimeoutException();
        return buildRide(
          id: id,
          version: 2,
          status: RideStatus.cancelled,
          cancellationReason: CancellationReason.riderCancelled,
        );
      };

      bloc.add(const ActiveRideCancelRequested());
      await pumpEventQueue();
      expect(bloc.state.ride, isNotNull);

      bloc.add(const ActiveRideCancelRequested());
      await pumpEventQueue();

      expect(rides.cancelKeys.toSet(), hasLength(1));
      expect(bloc.state.ride, isNull);
    });
  });

  group('connectivity and app lifecycle', () {
    test('refreshes from REST after the socket reconnects', () async {
      await start(buildRide(status: RideStatus.searching));
      rides.onGet = (id) async =>
          buildRide(id: id, version: 3, status: RideStatus.driverAssigned, driver: testDriver);

      tracking.setStatus(RealtimeConnectionStatus.reconnecting);
      await pumpEventQueue();
      expect(bloc.state.isRealtimeDegraded, isTrue);

      tracking.setStatus(RealtimeConnectionStatus.connected);
      await pumpEventQueue();

      expect(rides.getCalls, 1);
      expect(bloc.state.ride?.status, RideStatus.driverAssigned);
      expect(bloc.state.isRealtimeDegraded, isFalse);
    });

    test('pauses in the background and resumes with a refresh', () async {
      await start(buildRide(status: RideStatus.searching));

      bloc.add(const ActiveRideAppLifecycleChanged(inForeground: false));
      await pumpEventQueue();
      expect(tracking.pauseCalls, 1);

      bloc.add(const ActiveRideAppLifecycleChanged(inForeground: true));
      await pumpEventQueue();
      expect(tracking.resumeCalls, 1);
      expect(rides.getCalls, 1);
    });
  });
}
