import '../entities/ride_realtime_event.dart';

abstract interface class RideTrackingRepository {
  Stream<RideRealtimeEvent> get events;
  Stream<RealtimeConnectionStatus> get connectionStatus;
  RealtimeConnectionStatus get currentStatus;

  Future<void> track(String rideId);
  Future<void> stop();
  Future<void> pause();
  Future<void> resume();
}
