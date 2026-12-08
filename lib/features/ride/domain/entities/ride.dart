import 'package:equatable/equatable.dart';

import '../../../../core/domain/fare_breakdown.dart';
import '../../../../core/domain/geo_point.dart';
import '../../../../core/domain/place.dart';
import '../../../../core/domain/ride_category.dart';
import 'driver.dart';
import 'ride_status.dart';

class Ride extends Equatable {
  const Ride({
    required this.id,
    required this.version,
    required this.status,
    required this.category,
    required this.pickup,
    required this.dropoff,
    required this.estimatedFare,
    required this.tripDistanceKm,
    required this.tripDurationSeconds,
    required this.createdAt,
    required this.updatedAt,
    this.paymentMethod = 'cash',
    this.finalFare,
    this.driver,
    this.driverLocation,
    this.driverHeading,
    this.driverEtaSeconds,
    this.cancellationReason,
  });

  final String id;

  /// Incremented by the server on every state change; used to drop stale or
  /// duplicate updates.
  final int version;
  final RideStatus status;
  final RideCategory category;
  final Place pickup;
  final Place dropoff;
  final FareBreakdown estimatedFare;
  final FareBreakdown? finalFare;
  final double tripDistanceKm;
  final int tripDurationSeconds;
  final String paymentMethod;
  final Driver? driver;
  final GeoPoint? driverLocation;
  final double? driverHeading;
  final int? driverEtaSeconds;
  final CancellationReason? cancellationReason;
  final DateTime createdAt;
  final DateTime updatedAt;

  Ride withDriverLocation(GeoPoint location, double? heading, int? eta) => Ride(
        id: id,
        version: version,
        status: status,
        category: category,
        pickup: pickup,
        dropoff: dropoff,
        estimatedFare: estimatedFare,
        finalFare: finalFare,
        tripDistanceKm: tripDistanceKm,
        tripDurationSeconds: tripDurationSeconds,
        paymentMethod: paymentMethod,
        driver: driver,
        driverLocation: location,
        driverHeading: heading ?? driverHeading,
        driverEtaSeconds: eta ?? driverEtaSeconds,
        cancellationReason: cancellationReason,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  @override
  List<Object?> get props => [
        id,
        version,
        status,
        category,
        pickup,
        dropoff,
        estimatedFare,
        finalFare,
        tripDistanceKm,
        tripDurationSeconds,
        paymentMethod,
        driver,
        driverLocation,
        driverHeading,
        driverEtaSeconds,
        cancellationReason,
        createdAt,
        updatedAt,
      ];
}
