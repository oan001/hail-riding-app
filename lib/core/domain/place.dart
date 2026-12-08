import 'package:equatable/equatable.dart';

import 'geo_point.dart';

class Place extends Equatable {
  const Place({
    required this.id,
    required this.name,
    required this.address,
    required this.location,
  });

  final String id;
  final String name;
  final String address;
  final GeoPoint location;

  @override
  List<Object?> get props => [id, name, address, location];
}
