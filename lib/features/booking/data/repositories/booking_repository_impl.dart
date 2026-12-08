import '../../../../core/data/shared_json.dart';
import '../../../../core/domain/geo_point.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_paths.dart';
import '../../../../core/utils/json_reader.dart';
import '../../domain/entities/fare_estimate.dart';
import '../../domain/repositories/booking_repository.dart';
import '../models/fare_estimate_json.dart';

class BookingRepositoryImpl implements BookingRepository {
  const BookingRepositoryImpl(this._api);

  final ApiClient _api;

  @override
  Future<List<FareEstimate>> estimateFares({
    required GeoPoint pickup,
    required GeoPoint dropoff,
  }) async {
    final json = await _api.post(
      ApiPaths.estimate,
      data: {
        'pickup': GeoPointJson.toJson(pickup),
        'dropoff': GeoPointJson.toJson(dropoff),
      },
    );
    return parseResponse(
      () => json.reqList('estimates').map(FareEstimateJson.fromJson).toList(),
    );
  }
}
