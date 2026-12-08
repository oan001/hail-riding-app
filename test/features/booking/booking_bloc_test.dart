import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hail_riding/core/domain/ride_category.dart';
import 'package:hail_riding/core/errors/app_exception.dart';
import 'package:hail_riding/features/booking/domain/usecases/booking_usecases.dart';
import 'package:hail_riding/features/booking/presentation/bloc/booking_bloc.dart';
import 'package:hail_riding/features/places/domain/place_repository.dart';
import 'package:hail_riding/features/ride/domain/entities/ride.dart';
import 'package:hail_riding/features/ride/domain/entities/ride_status.dart';

import '../../helpers/fakes.dart';

void main() {
  late FakeBookingRepository bookingRepo;
  late FakeRideRepository rideRepo;
  late FakeConnectivity connectivity;
  late BookingBloc bloc;

  BookingBloc build() => BookingBloc(
        estimateFares: EstimateFares(bookingRepo),
        requestRide: RequestRide(rideRepo),
        getCurrentLocation: GetCurrentLocation(FakePlaceRepository()),
        connectivity: connectivity,
      );

  Future<void> selectRoute() async {
    bloc
      ..add(const BookingPickupChanged(pickupPlace))
      ..add(const BookingDropoffChanged(dropoffPlace));
    await pumpEventQueue();
  }

  setUp(() {
    bookingRepo = FakeBookingRepository();
    rideRepo = FakeRideRepository()
      ..onRequest = (_) async => buildRide(status: RideStatus.requested);
    connectivity = FakeConnectivity();
    bloc = build();
  });

  tearDown(() => bloc.close());

  test('loads fare estimates once both places are set and defaults to Go', () async {
    await selectRoute();

    expect(bloc.state.estimatesStatus, LoadStatus.success);
    expect(bloc.state.estimates, hasLength(RideCategory.values.length));
    expect(bloc.state.selectedCategory, RideCategory.economy);
    expect(bloc.state.canRequest, isTrue);
  });

  test('surfaces estimate failures and recovers on retry', () async {
    bookingRepo.onEstimate = () async => throw const RequestTimeoutException();
    await selectRoute();
    expect(bloc.state.estimatesStatus, LoadStatus.failure);
    expect(bloc.state.estimatesError, isA<RequestTimeoutException>());

    bookingRepo.onEstimate = null;
    bloc.add(const BookingEstimatesRequested());
    await pumpEventQueue();
    expect(bloc.state.estimatesStatus, LoadStatus.success);
    expect(bloc.state.estimatesError, isNull);
  });

  test('rapid repeated taps create a single booking request', () async {
    await selectRoute();
    final pending = Completer<Ride>();
    rideRepo.onRequest = (_) => pending.future;

    for (var i = 0; i < 5; i++) {
      bloc.add(const BookingRideRequested());
    }
    await pumpEventQueue();
    expect(bloc.state.isSubmitting, isTrue);

    pending.complete(buildRide());
    await pumpEventQueue();

    expect(rideRepo.requestKeys, hasLength(1));
    expect(bloc.state.submitStatus, SubmitStatus.success);
    expect(bloc.state.createdRide?.id, 'ride_1');
  });

  test('offline booking fails fast and keeps the key for the retry', () async {
    await selectRoute();
    connectivity.online = false;

    bloc.add(const BookingRideRequested());
    await pumpEventQueue();

    expect(bloc.state.submitStatus, SubmitStatus.failure);
    expect(bloc.state.submitError, isA<NetworkException>());
    expect(rideRepo.requestKeys, isEmpty);
    final key = bloc.state.idempotencyKey;
    expect(key, isNotNull);

    connectivity.online = true;
    bloc.add(const BookingRideRequested());
    await pumpEventQueue();

    expect(rideRepo.requestKeys, [key]);
    expect(bloc.state.submitStatus, SubmitStatus.success);
  });

  test('retrying after a server error reuses the same idempotency key', () async {
    await selectRoute();
    var attempts = 0;
    rideRepo.onRequest = (_) async {
      if (attempts++ == 0) throw const ServerException(503);
      return buildRide();
    };

    bloc.add(const BookingRideRequested());
    await pumpEventQueue();
    expect(bloc.state.submitStatus, SubmitStatus.failure);

    bloc.add(const BookingRideRequested());
    await pumpEventQueue();

    expect(rideRepo.requestKeys, hasLength(2));
    expect(rideRepo.requestKeys.toSet(), hasLength(1));
    expect(bloc.state.submitStatus, SubmitStatus.success);
  });

  test('changing the ride type starts a new booking intent', () async {
    await selectRoute();
    rideRepo.onRequest = (_) async => throw const NetworkException();

    bloc.add(const BookingRideRequested());
    await pumpEventQueue();
    final firstKey = bloc.state.idempotencyKey;

    bloc.add(const BookingCategorySelected(RideCategory.comfort));
    await pumpEventQueue();
    expect(bloc.state.idempotencyKey, isNull);

    bloc.add(const BookingRideRequested());
    await pumpEventQueue();
    expect(rideRepo.requestKeys.last, isNot(firstKey));
  });

  test('an existing active ride is returned instead of an error', () async {
    await selectRoute();
    rideRepo.onRequest = (_) async => throw const ConflictException(
          code: 'active_ride_exists',
          message: 'You already have an active ride.',
          details: {'rideId': 'ride_9'},
        );
    rideRepo.onGet = (id) async => buildRide(id: id, status: RideStatus.searching);

    bloc.add(const BookingRideRequested());
    await pumpEventQueue();

    expect(bloc.state.submitStatus, SubmitStatus.success);
    expect(bloc.state.createdRide?.id, 'ride_9');
  });

  test('pickup and destination cannot be the same place', () async {
    bloc
      ..add(const BookingPickupChanged(pickupPlace))
      ..add(const BookingDropoffChanged(pickupPlace));
    await pumpEventQueue();

    expect(bloc.state.estimatesStatus, LoadStatus.failure);
    expect(bloc.state.estimatesError, isA<ValidationException>());
    expect(bookingRepo.calls, 0);
  });
}
