import 'dart:async';

import 'package:hail_riding/core/connectivity/connectivity_service.dart';
import 'package:hail_riding/core/domain/fare_breakdown.dart';
import 'package:hail_riding/core/domain/geo_point.dart';
import 'package:hail_riding/core/domain/place.dart';
import 'package:hail_riding/core/domain/ride_category.dart';
import 'package:hail_riding/features/booking/domain/entities/fare_estimate.dart';
import 'package:hail_riding/features/booking/domain/repositories/booking_repository.dart';
import 'package:hail_riding/features/booking/domain/services/fare_calculator.dart';
import 'package:hail_riding/features/places/domain/place_repository.dart';
import 'package:hail_riding/features/ride/domain/entities/driver.dart';
import 'package:hail_riding/features/ride/domain/entities/ride.dart';
import 'package:hail_riding/features/ride/domain/entities/ride_realtime_event.dart';
import 'package:hail_riding/features/ride/domain/entities/ride_status.dart';
import 'package:hail_riding/features/ride/domain/repositories/active_ride_store.dart';
import 'package:hail_riding/features/ride/domain/repositories/ride_repository.dart';
import 'package:hail_riding/features/ride/domain/repositories/ride_tracking_repository.dart';

const pickupPlace = Place(
  id: 'pickup',
  name: 'Frere Hall',
  address: 'Fatima Jinnah Road',
  location: GeoPoint(24.8475, 67.0329),
);

const dropoffPlace = Place(
  id: 'dropoff',
  name: 'Port Grand',
  address: 'Native Jetty Bridge',
  location: GeoPoint(24.8400, 66.9860),
);

const testDriver = Driver(
  id: 'drv_1',
  name: 'Imran Qureshi',
  rating: 4.9,
  totalTrips: 100,
  phone: '+92 300 0000000',
  vehicle: Vehicle(make: 'Toyota', model: 'Corolla', color: 'White', plate: 'ABC-123'),
);

final testFare = const FareCalculator().calculate(
  category: RideCategory.economy,
  distanceKm: 10,
  durationSeconds: 1200,
);

Ride buildRide({
  String id = 'ride_1',
  int version = 1,
  RideStatus status = RideStatus.requested,
  Driver? driver,
  GeoPoint? driverLocation,
  CancellationReason? cancellationReason,
  FareBreakdown? finalFare,
}) =>
    Ride(
      id: id,
      version: version,
      status: status,
      category: RideCategory.economy,
      pickup: pickupPlace,
      dropoff: dropoffPlace,
      estimatedFare: testFare,
      finalFare: finalFare,
      tripDistanceKm: 10,
      tripDurationSeconds: 1200,
      driver: driver,
      driverLocation: driverLocation,
      cancellationReason: cancellationReason,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );

List<FareEstimate> buildEstimates() => [
      for (final category in RideCategory.values)
        FareEstimate(
          category: category,
          fare: const FareCalculator().calculate(
            category: category,
            distanceKm: 10,
            durationSeconds: 1200,
          ),
          pickupEtaSeconds: 240,
          tripDistanceKm: 10,
          tripDurationSeconds: 1200,
          available: true,
        ),
    ];

class FakeRideRepository implements RideRepository {
  Future<Ride> Function(String idempotencyKey)? onRequest;
  Future<Ride> Function(String rideId)? onGet;
  Future<Ride> Function(String rideId, String idempotencyKey)? onCancel;

  final requestKeys = <String>[];
  final cancelKeys = <String>[];
  int getCalls = 0;

  @override
  Future<Ride> requestRide({
    required Place pickup,
    required Place dropoff,
    required RideCategory category,
    required String idempotencyKey,
  }) {
    requestKeys.add(idempotencyKey);
    return onRequest!(idempotencyKey);
  }

  @override
  Future<Ride> getRide(String rideId) {
    getCalls++;
    return onGet?.call(rideId) ?? Future.value(buildRide(id: rideId));
  }

  @override
  Future<Ride> cancelRide(String rideId, {required String idempotencyKey}) {
    cancelKeys.add(idempotencyKey);
    return onCancel!(rideId, idempotencyKey);
  }
}

class FakeBookingRepository implements BookingRepository {
  Future<List<FareEstimate>> Function()? onEstimate;
  int calls = 0;

  @override
  Future<List<FareEstimate>> estimateFares({
    required GeoPoint pickup,
    required GeoPoint dropoff,
  }) {
    calls++;
    return onEstimate?.call() ?? Future.value(buildEstimates());
  }
}

class FakePlaceRepository implements PlaceRepository {
  @override
  Future<Place> currentLocation() async => pickupPlace;

  @override
  Future<List<Place>> search(String query) async => [pickupPlace, dropoffPlace];
}

class FakeConnectivity implements ConnectivityService {
  FakeConnectivity({this.online = true});

  bool online;

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> get onStatusChange => const Stream.empty();
}

class FakeActiveRideStore implements ActiveRideStore {
  String? value;

  @override
  String? read() => value;

  @override
  Future<void> save(String rideId) async => value = rideId;

  @override
  Future<void> clear() async => value = null;
}

class FakeTrackingRepository implements RideTrackingRepository {
  final _events = StreamController<RideRealtimeEvent>.broadcast();
  final _status = StreamController<RealtimeConnectionStatus>.broadcast();
  final tracked = <String>[];
  int stopCalls = 0;
  int pauseCalls = 0;
  int resumeCalls = 0;

  @override
  RealtimeConnectionStatus currentStatus = RealtimeConnectionStatus.disconnected;

  void emit(RideRealtimeEvent event) => _events.add(event);

  void setStatus(RealtimeConnectionStatus status) {
    currentStatus = status;
    _status.add(status);
  }

  @override
  Stream<RideRealtimeEvent> get events => _events.stream;

  @override
  Stream<RealtimeConnectionStatus> get connectionStatus => _status.stream;

  @override
  Future<void> track(String rideId) async => tracked.add(rideId);

  @override
  Future<void> stop() async => stopCalls++;

  @override
  Future<void> pause() async => pauseCalls++;

  @override
  Future<void> resume() async => resumeCalls++;
}
