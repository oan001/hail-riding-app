import 'package:equatable/equatable.dart';

class Vehicle extends Equatable {
  const Vehicle({
    required this.make,
    required this.model,
    required this.color,
    required this.plate,
  });

  final String make;
  final String model;
  final String color;
  final String plate;

  String get description => '$color $make $model';

  @override
  List<Object?> get props => [make, model, color, plate];
}

class Driver extends Equatable {
  const Driver({
    required this.id,
    required this.name,
    required this.rating,
    required this.totalTrips,
    required this.phone,
    required this.vehicle,
  });

  final String id;
  final String name;
  final double rating;
  final int totalTrips;
  final String phone;
  final Vehicle vehicle;

  String get initials => name
      .split(' ')
      .where((p) => p.isNotEmpty)
      .take(2)
      .map((p) => p[0].toUpperCase())
      .join();

  @override
  List<Object?> get props => [id, name, rating, totalTrips, phone, vehicle];
}
