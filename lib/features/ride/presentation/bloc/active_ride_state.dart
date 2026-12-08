part of 'active_ride_bloc.dart';

class RideNotice extends Equatable {
  const RideNotice({required this.id, required this.message, this.isError = false});

  final int id;
  final String message;
  final bool isError;

  @override
  List<Object?> get props => [id, message, isError];
}

class ActiveRideState extends Equatable {
  const ActiveRideState({
    this.ride,
    this.connection = RealtimeConnectionStatus.disconnected,
    this.isDriverLocationStale = false,
    this.isCancelling = false,
    this.notice,
  });

  final Ride? ride;
  final RealtimeConnectionStatus connection;
  final bool isDriverLocationStale;
  final bool isCancelling;
  final RideNotice? notice;

  bool get hasActiveRide => ride?.status.isActive ?? false;

  bool get isRealtimeDegraded =>
      hasActiveRide && connection != RealtimeConnectionStatus.connected;

  ActiveRideState copyWith({
    Ride? ride,
    RealtimeConnectionStatus? connection,
    bool? isDriverLocationStale,
    bool? isCancelling,
    RideNotice? notice,
    bool clearNotice = false,
  }) =>
      ActiveRideState(
        ride: ride ?? this.ride,
        connection: connection ?? this.connection,
        isDriverLocationStale: isDriverLocationStale ?? this.isDriverLocationStale,
        isCancelling: isCancelling ?? this.isCancelling,
        notice: clearNotice ? null : notice ?? this.notice,
      );

  @override
  List<Object?> get props =>
      [ride, connection, isDriverLocationStale, isCancelling, notice];
}
