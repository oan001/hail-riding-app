import '../../../../core/domain/place.dart';
import '../../../../core/domain/ride_category.dart';
import '../entities/ride.dart';

abstract interface class RideRepository {
  Future<Ride> requestRide({
    required Place pickup,
    required Place dropoff,
    required RideCategory category,
    required String idempotencyKey,
  });

  Future<Ride> getRide(String rideId);

  Future<Ride> cancelRide(String rideId, {required String idempotencyKey});
}
