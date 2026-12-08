import 'package:equatable/equatable.dart';

import '../../../../core/domain/geo_point.dart';
import 'ride.dart';

enum RealtimeConnectionStatus { disconnected, connecting, connected, reconnecting }

sealed class RideRealtimeEvent extends Equatable {
  const RideRealtimeEvent();

  String get rideId;
}

/// Full ride snapshot pushed on every state change. Snapshots (rather than
/// deltas) keep the client correct even when it misses events.
final class RideUpdatedEvent extends RideRealtimeEvent {
  const RideUpdatedEvent({required this.event, required this.ride});

  final String event;
  final Ride ride;

  @override
  String get rideId => ride.id;

  @override
  List<Object?> get props => [event, ride];
}

final class DriverLocationEvent extends RideRealtimeEvent {
  const DriverLocationEvent({
    required this.rideId,
    required this.location,
    required this.sequence,
    this.heading,
    this.etaSeconds,
  });

  @override
  final String rideId;
  final GeoPoint location;
  final int sequence;
  final double? heading;
  final int? etaSeconds;

  @override
  List<Object?> get props => [rideId, location, sequence, heading, etaSeconds];
}
