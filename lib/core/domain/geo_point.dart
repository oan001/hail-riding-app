import 'dart:math' as math;

import 'package:equatable/equatable.dart';

class GeoPoint extends Equatable {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  GeoPoint lerp(GeoPoint other, double t) => GeoPoint(
        latitude + (other.latitude - latitude) * t,
        longitude + (other.longitude - longitude) * t,
      );

  double distanceKmTo(GeoPoint other) {
    const earthRadiusKm = 6371.0;
    final dLat = _rad(other.latitude - latitude);
    final dLng = _rad(other.longitude - longitude);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(latitude)) *
            math.cos(_rad(other.latitude)) *
            math.pow(math.sin(dLng / 2), 2);
    return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  double bearingTo(GeoPoint other) {
    final lat1 = _rad(latitude);
    final lat2 = _rad(other.latitude);
    final dLng = _rad(other.longitude - longitude);
    final y = math.sin(dLng) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  static double _rad(double deg) => deg * math.pi / 180;

  @override
  List<Object?> get props => [latitude, longitude];
}

/// Road-like path between two points: an L-shaped polyline the map draws and
/// the simulated driver follows.
List<GeoPoint> routeWaypoints(GeoPoint from, GeoPoint to) =>
    [from, GeoPoint(from.latitude, to.longitude), to];

List<GeoPoint> samplePath(List<GeoPoint> waypoints, int steps) {
  if (waypoints.length < 2 || steps < 1) return List.of(waypoints);
  final legs = <double>[];
  for (var i = 0; i < waypoints.length - 1; i++) {
    legs.add(waypoints[i].distanceKmTo(waypoints[i + 1]));
  }
  final total = legs.fold<double>(0, (a, b) => a + b);
  if (total == 0) return List.filled(steps + 1, waypoints.first);

  return List.generate(steps + 1, (i) {
    var remaining = total * i / steps;
    for (var leg = 0; leg < legs.length; leg++) {
      if (remaining <= legs[leg] || leg == legs.length - 1) {
        final t = legs[leg] == 0 ? 1.0 : (remaining / legs[leg]).clamp(0.0, 1.0);
        return waypoints[leg].lerp(waypoints[leg + 1], t);
      }
      remaining -= legs[leg];
    }
    return waypoints.last;
  });
}
