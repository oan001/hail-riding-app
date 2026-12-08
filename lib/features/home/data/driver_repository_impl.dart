import '../../../core/data/shared_json.dart';
import '../../../core/domain/geo_point.dart';
import '../../../core/domain/ride_category.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_paths.dart';
import '../../../core/utils/json_reader.dart';
import '../domain/nearby_drivers.dart';

abstract final class NearbyDriverJson {
  static NearbyDriver fromJson(Map<String, dynamic> json) => NearbyDriver(
        id: json.req<String>('id'),
        location: GeoPointJson.fromJson(json.reqMap('location')),
        heading: json.reqDouble('heading'),
        category: RideCategory.fromWire(json.req<String>('category')),
        etaSeconds: json.reqInt('etaSeconds'),
      );

  static Map<String, dynamic> toJson(NearbyDriver d) => {
        'id': d.id,
        'location': GeoPointJson.toJson(d.location),
        'heading': d.heading,
        'category': d.category.wireName,
        'etaSeconds': d.etaSeconds,
      };
}

class DriverRepositoryImpl implements DriverRepository {
  const DriverRepositoryImpl(this._api);

  final ApiClient _api;

  @override
  Future<List<NearbyDriver>> nearbyDrivers(
    GeoPoint near, {
    double radiusKm = 3,
  }) async {
    final json = await _api.get(
      ApiPaths.nearbyDrivers,
      query: {'lat': near.latitude, 'lng': near.longitude, 'radiusKm': radiusKm},
    );
    return parseResponse(
      () => json.reqList('drivers').map(NearbyDriverJson.fromJson).toList(),
    );
  }
}
