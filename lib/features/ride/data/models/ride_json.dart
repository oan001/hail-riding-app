import '../../../../core/data/shared_json.dart';
import '../../../../core/domain/ride_category.dart';
import '../../../../core/utils/json_reader.dart';
import '../../domain/entities/driver.dart';
import '../../domain/entities/ride.dart';
import '../../domain/entities/ride_realtime_event.dart';
import '../../domain/entities/ride_status.dart';

abstract final class DriverJson {
  static Driver fromJson(Map<String, dynamic> json) {
    final vehicle = json.reqMap('vehicle');
    return Driver(
      id: json.req<String>('id'),
      name: json.req<String>('name'),
      rating: json.reqDouble('rating'),
      totalTrips: json.reqInt('totalTrips'),
      phone: json.req<String>('phone'),
      vehicle: Vehicle(
        make: vehicle.req<String>('make'),
        model: vehicle.req<String>('model'),
        color: vehicle.req<String>('color'),
        plate: vehicle.req<String>('plate'),
      ),
    );
  }

  static Map<String, dynamic> toJson(Driver d) => {
        'id': d.id,
        'name': d.name,
        'rating': d.rating,
        'totalTrips': d.totalTrips,
        'phone': d.phone,
        'vehicle': {
          'make': d.vehicle.make,
          'model': d.vehicle.model,
          'color': d.vehicle.color,
          'plate': d.vehicle.plate,
        },
      };
}

abstract final class RideJson {
  static Ride fromJson(Map<String, dynamic> json) {
    final driver = json.optMap('driver');
    final location = json.optMap('driverLocation');
    final finalFare = json.optMap('finalFare');
    final reason = json.opt<String>('cancellationReason');
    return Ride(
      id: json.req<String>('id'),
      version: json.reqInt('version'),
      status: RideStatus.fromWire(json.req<String>('status')),
      category: RideCategory.fromWire(json.req<String>('category')),
      pickup: PlaceJson.fromJson(json.reqMap('pickup')),
      dropoff: PlaceJson.fromJson(json.reqMap('dropoff')),
      estimatedFare: FareJson.fromJson(json.reqMap('estimatedFare')),
      finalFare: finalFare == null ? null : FareJson.fromJson(finalFare),
      tripDistanceKm: json.reqDouble('tripDistanceKm'),
      tripDurationSeconds: json.reqInt('tripDurationSeconds'),
      paymentMethod: json.req<String>('paymentMethod'),
      driver: driver == null ? null : DriverJson.fromJson(driver),
      driverLocation: location == null ? null : GeoPointJson.fromJson(location),
      driverHeading: json.optDouble('driverHeading'),
      driverEtaSeconds: json.optInt('driverEtaSeconds'),
      cancellationReason:
          reason == null ? null : CancellationReason.fromWire(reason),
      createdAt: json.reqDate('createdAt'),
      updatedAt: json.reqDate('updatedAt'),
    );
  }

  static Map<String, dynamic> toJson(Ride r) => {
        'id': r.id,
        'version': r.version,
        'status': r.status.wireName,
        'category': r.category.wireName,
        'pickup': PlaceJson.toJson(r.pickup),
        'dropoff': PlaceJson.toJson(r.dropoff),
        'estimatedFare': FareJson.toJson(r.estimatedFare),
        'finalFare': r.finalFare == null ? null : FareJson.toJson(r.finalFare!),
        'tripDistanceKm': r.tripDistanceKm,
        'tripDurationSeconds': r.tripDurationSeconds,
        'paymentMethod': r.paymentMethod,
        'driver': r.driver == null ? null : DriverJson.toJson(r.driver!),
        'driverLocation': r.driverLocation == null
            ? null
            : GeoPointJson.toJson(r.driverLocation!),
        'driverHeading': r.driverHeading,
        'driverEtaSeconds': r.driverEtaSeconds,
        'cancellationReason': r.cancellationReason?.wireName,
        'createdAt': r.createdAt.toUtc().toIso8601String(),
        'updatedAt': r.updatedAt.toUtc().toIso8601String(),
      };
}

abstract final class RideEventJson {
  static const rideUpdated = 'ride.updated';
  static const driverLocation = 'driver.location';

  /// Returns null for control frames (pong, subscribed, ...).
  static RideRealtimeEvent? fromJson(Map<String, dynamic> json) =>
      switch (json.req<String>('type')) {
        rideUpdated => RideUpdatedEvent(
            event: json.req<String>('event'),
            ride: RideJson.fromJson(json.reqMap('ride')),
          ),
        driverLocation => DriverLocationEvent(
            rideId: json.req<String>('rideId'),
            location: GeoPointJson.fromJson(json.reqMap('location')),
            sequence: json.reqInt('sequence'),
            heading: json.optDouble('heading'),
            etaSeconds: json.optInt('etaSeconds'),
          ),
        _ => null,
      };

  static Map<String, dynamic> toJson(RideRealtimeEvent e) => switch (e) {
        RideUpdatedEvent() => {
            'type': rideUpdated,
            'event': e.event,
            'ride': RideJson.toJson(e.ride),
          },
        DriverLocationEvent() => {
            'type': driverLocation,
            'rideId': e.rideId,
            'location': GeoPointJson.toJson(e.location),
            'sequence': e.sequence,
            'heading': e.heading,
            'etaSeconds': e.etaSeconds,
          },
      };
}
