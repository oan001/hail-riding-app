import '../../../../core/domain/place.dart';
import '../../../../core/domain/ride_category.dart';
import '../../domain/entities/ride.dart';
import '../../domain/repositories/ride_repository.dart';
import '../datasources/ride_remote_data_source.dart';

class RideRepositoryImpl implements RideRepository {
  const RideRepositoryImpl(this._remote);

  final RideRemoteDataSource _remote;

  @override
  Future<Ride> requestRide({
    required Place pickup,
    required Place dropoff,
    required RideCategory category,
    required String idempotencyKey,
  }) =>
      _remote.createRide(
        pickup: pickup,
        dropoff: dropoff,
        category: category,
        idempotencyKey: idempotencyKey,
      );

  @override
  Future<Ride> getRide(String rideId) => _remote.getRide(rideId);

  @override
  Future<Ride> cancelRide(String rideId, {required String idempotencyKey}) =>
      _remote.cancelRide(rideId, idempotencyKey: idempotencyKey);
}
