import '../../../../core/errors/app_exception.dart';
import '../entities/ride.dart';
import '../repositories/active_ride_store.dart';
import '../repositories/ride_repository.dart';

class GetRide {
  const GetRide(this._repository);

  final RideRepository _repository;

  Future<Ride> call(String rideId) => _repository.getRide(rideId);
}

class CancelRide {
  const CancelRide(this._repository);

  final RideRepository _repository;

  Future<Ride> call(String rideId, {required String idempotencyKey}) =>
      _repository.cancelRide(rideId, idempotencyKey: idempotencyKey);
}

/// Returns the ride saved before the app was killed, if it is still active.
class RestoreActiveRide {
  const RestoreActiveRide(this._repository, this._store);

  final RideRepository _repository;
  final ActiveRideStore _store;

  Future<Ride?> call() async {
    final id = _store.read();
    if (id == null) return null;
    try {
      final ride = await _repository.getRide(id);
      if (ride.status.isActive) return ride;
      await _store.clear();
      return null;
    } on NotFoundException {
      await _store.clear();
      return null;
    }
  }
}
