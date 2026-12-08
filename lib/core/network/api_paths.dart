abstract final class ApiPaths {
  static const session = '/api/auth/session';
  static const estimate = '/api/rides/estimate';
  static const rides = '/api/rides';
  static String ride(String id) => '/api/rides/$id';
  static String cancelRide(String id) => '/api/rides/$id/cancel';
  static const nearbyDrivers = '/api/drivers/nearby';
}
