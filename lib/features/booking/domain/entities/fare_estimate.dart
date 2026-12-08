import 'package:equatable/equatable.dart';

import '../../../../core/domain/fare_breakdown.dart';
import '../../../../core/domain/ride_category.dart';

class FareEstimate extends Equatable {
  const FareEstimate({
    required this.category,
    required this.fare,
    required this.pickupEtaSeconds,
    required this.tripDistanceKm,
    required this.tripDurationSeconds,
    required this.available,
  });

  final RideCategory category;
  final FareBreakdown fare;
  final int pickupEtaSeconds;
  final double tripDistanceKm;
  final int tripDurationSeconds;
  final bool available;

  @override
  List<Object?> get props => [
        category,
        fare,
        pickupEtaSeconds,
        tripDistanceKm,
        tripDurationSeconds,
        available,
      ];
}
