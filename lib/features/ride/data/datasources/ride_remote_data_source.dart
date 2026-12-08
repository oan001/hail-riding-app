import '../../../../core/data/shared_json.dart';
import '../../../../core/domain/place.dart';
import '../../../../core/domain/ride_category.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_paths.dart';
import '../../../../core/utils/json_reader.dart';
import '../../domain/entities/ride.dart';
import '../models/ride_json.dart';

class RideRemoteDataSource {
  const RideRemoteDataSource(this._api);

  final ApiClient _api;

  Future<Ride> createRide({
    required Place pickup,
    required Place dropoff,
    required RideCategory category,
    required String idempotencyKey,
  }) async {
    final json = await _api.post(
      ApiPaths.rides,
      idempotencyKey: idempotencyKey,
      data: {
        'pickup': PlaceJson.toJson(pickup),
        'dropoff': PlaceJson.toJson(dropoff),
        'category': category.wireName,
        'paymentMethod': 'cash',
      },
    );
    return _parseRide(json);
  }

  Future<Ride> getRide(String id) async =>
      _parseRide(await _api.get(ApiPaths.ride(id)));

  Future<Ride> cancelRide(String id, {required String idempotencyKey}) async {
    final json = await _api.post(
      ApiPaths.cancelRide(id),
      idempotencyKey: idempotencyKey,
      data: {'reason': 'rider_cancelled'},
    );
    return _parseRide(json);
  }

  Ride _parseRide(Map<String, dynamic> json) =>
      parseResponse(() => RideJson.fromJson(json.reqMap('ride')));
}
