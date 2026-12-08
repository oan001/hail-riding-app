import 'package:equatable/equatable.dart';

import '../../../core/domain/geo_point.dart';
import '../../../core/domain/ride_category.dart';

class NearbyDriver extends Equatable {
  const NearbyDriver({
    required this.id,
    required this.location,
    required this.heading,
    required this.category,
    required this.etaSeconds,
  });

  final String id;
  final GeoPoint location;
  final double heading;
  final RideCategory category;
  final int etaSeconds;

  @override
  List<Object?> get props => [id, location, heading, category, etaSeconds];
}

abstract interface class DriverRepository {
  Future<List<NearbyDriver>> nearbyDrivers(GeoPoint near, {double radiusKm});
}

class GetNearbyDrivers {
  const GetNearbyDrivers(this._repository);

  final DriverRepository _repository;

  Future<List<NearbyDriver>> call(GeoPoint near) =>
      _repository.nearbyDrivers(near, radiusKm: 3);
}
