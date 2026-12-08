import '../../../../core/domain/place.dart';
import '../../../../core/domain/ride_category.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../ride/domain/entities/ride.dart';
import '../../../ride/domain/repositories/ride_repository.dart';
import '../entities/fare_estimate.dart';
import '../repositories/booking_repository.dart';

class EstimateFares {
  const EstimateFares(this._repository);

  final BookingRepository _repository;

  Future<List<FareEstimate>> call({
    required Place pickup,
    required Place dropoff,
  }) {
    if (pickup.location == dropoff.location) {
      throw const ValidationException(
        'Pickup and destination must be different places.',
      );
    }
    return _repository.estimateFares(
      pickup: pickup.location,
      dropoff: dropoff.location,
    );
  }
}

class RequestRide {
  const RequestRide(this._repository);

  final RideRepository _repository;

  /// If the rider already has an active ride (409 active_ride_exists), that
  /// ride is returned instead of failing, so a lost response can't strand them.
  Future<Ride> call({
    required Place pickup,
    required Place dropoff,
    required RideCategory category,
    required String idempotencyKey,
  }) async {
    try {
      return await _repository.requestRide(
        pickup: pickup,
        dropoff: dropoff,
        category: category,
        idempotencyKey: idempotencyKey,
      );
    } on ConflictException catch (e) {
      final existingId = e.details['rideId'];
      if (e.code == 'active_ride_exists' && existingId is String) {
        return _repository.getRide(existingId);
      }
      rethrow;
    }
  }
}
