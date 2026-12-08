import 'dart:math' as math;

import '../../../../core/domain/geo_point.dart';

class RouteEstimate {
  const RouteEstimate({required this.distanceKm, required this.durationSeconds});

  final double distanceKm;
  final int durationSeconds;
}

/// Straight-line distance scaled by a road factor at an average city speed.
/// A production backend would use a routing engine instead.
class RouteEstimator {
  const RouteEstimator({this.roadFactor = 1.3, this.averageSpeedKmh = 24});

  final double roadFactor;
  final double averageSpeedKmh;

  RouteEstimate estimate(GeoPoint from, GeoPoint to) {
    final km = from.distanceKmTo(to) * roadFactor;
    final seconds = km / averageSpeedKmh * 3600;
    return RouteEstimate(
      distanceKm: (km * 10).round() / 10,
      durationSeconds: math.max(60, seconds.round()),
    );
  }
}
