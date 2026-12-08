part of 'active_ride_bloc.dart';

sealed class ActiveRideEvent extends Equatable {
  const ActiveRideEvent();

  @override
  List<Object?> get props => [];
}

final class ActiveRideStarted extends ActiveRideEvent {
  const ActiveRideStarted(this.ride);

  final Ride ride;

  @override
  List<Object?> get props => [ride];
}

final class ActiveRideRefreshRequested extends ActiveRideEvent {
  const ActiveRideRefreshRequested();
}

final class ActiveRideCancelRequested extends ActiveRideEvent {
  const ActiveRideCancelRequested();
}

final class ActiveRideSummaryDismissed extends ActiveRideEvent {
  const ActiveRideSummaryDismissed();
}

final class ActiveRideNoticeConsumed extends ActiveRideEvent {
  const ActiveRideNoticeConsumed();
}

final class ActiveRideAppLifecycleChanged extends ActiveRideEvent {
  const ActiveRideAppLifecycleChanged({required this.inForeground});

  final bool inForeground;

  @override
  List<Object?> get props => [inForeground];
}

final class ActiveRideLocationWatchdogTicked extends ActiveRideEvent {
  const ActiveRideLocationWatchdogTicked();
}

final class _RealtimeEventReceived extends ActiveRideEvent {
  const _RealtimeEventReceived(this.event);

  final RideRealtimeEvent event;

  @override
  List<Object?> get props => [event];
}

final class _ConnectionChanged extends ActiveRideEvent {
  const _ConnectionChanged(this.status);

  final RealtimeConnectionStatus status;

  @override
  List<Object?> get props => [status];
}
