import 'dart:math' as math;

import '../../../../core/domain/fare_breakdown.dart';
import '../../../../core/domain/ride_category.dart';

class FarePolicy {
  const FarePolicy({
    required this.baseFare,
    required this.perKm,
    required this.perMinute,
    required this.minimumFare,
    required this.bookingFee,
  });

  final double baseFare;
  final double perKm;
  final double perMinute;
  final double minimumFare;
  final double bookingFee;
}

/// total = round(max((base + km*perKm + min*perMinute) * surge, minimum) + bookingFee)
class FareCalculator {
  const FareCalculator({
    this.policies = defaultPolicies,
    this.currency = 'PKR',
    this.roundTo = 10,
    this.maxSurge = 3.0,
  });

  static const defaultPolicies = <RideCategory, FarePolicy>{
    RideCategory.bike: FarePolicy(
        baseFare: 50, perKm: 18, perMinute: 2, minimumFare: 100, bookingFee: 10),
    RideCategory.economy: FarePolicy(
        baseFare: 100, perKm: 35, perMinute: 5, minimumFare: 200, bookingFee: 20),
    RideCategory.comfort: FarePolicy(
        baseFare: 150, perKm: 45, perMinute: 6, minimumFare: 300, bookingFee: 20),
    RideCategory.xl: FarePolicy(
        baseFare: 200, perKm: 60, perMinute: 8, minimumFare: 400, bookingFee: 30),
    RideCategory.business: FarePolicy(
        baseFare: 300, perKm: 75, perMinute: 10, minimumFare: 600, bookingFee: 30),
  };

  final Map<RideCategory, FarePolicy> policies;
  final String currency;
  final int roundTo;
  final double maxSurge;

  FareBreakdown calculate({
    required RideCategory category,
    required double distanceKm,
    required int durationSeconds,
    double surgeMultiplier = 1.0,
  }) {
    if (distanceKm < 0 || durationSeconds < 0) {
      throw ArgumentError('Distance and duration must not be negative');
    }
    final policy = policies[category];
    if (policy == null) throw ArgumentError('No fare policy for $category');

    final surge = surgeMultiplier.clamp(1.0, maxSurge).toDouble();
    final distanceFare = distanceKm * policy.perKm;
    final timeFare = durationSeconds / 60 * policy.perMinute;
    final metered = (policy.baseFare + distanceFare + timeFare) * surge;
    final minimumApplied = metered < policy.minimumFare;
    final total = _round(math.max(metered, policy.minimumFare) + policy.bookingFee);

    return FareBreakdown(
      baseFare: policy.baseFare,
      distanceFare: _cents(distanceFare),
      timeFare: _cents(timeFare),
      bookingFee: policy.bookingFee,
      surgeMultiplier: surge,
      minimumFareApplied: minimumApplied,
      total: total,
      currency: currency,
    );
  }

  double _round(double value) => (value / roundTo).round() * roundTo.toDouble();

  double _cents(double value) => (value * 100).round() / 100;
}
