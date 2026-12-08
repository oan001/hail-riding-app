abstract interface class ActiveRideStore {
  String? read();
  Future<void> save(String rideId);
  Future<void> clear();
}
