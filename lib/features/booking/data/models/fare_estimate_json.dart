import '../../../../core/data/shared_json.dart';
import '../../../../core/domain/ride_category.dart';
import '../../../../core/utils/json_reader.dart';
import '../../domain/entities/fare_estimate.dart';

abstract final class FareEstimateJson {
  static FareEstimate fromJson(Map<String, dynamic> json) => FareEstimate(
        category: RideCategory.fromWire(json.req<String>('category')),
        fare: FareJson.fromJson(json.reqMap('fare')),
        pickupEtaSeconds: json.reqInt('pickupEtaSeconds'),
        tripDistanceKm: json.reqDouble('tripDistanceKm'),
        tripDurationSeconds: json.reqInt('tripDurationSeconds'),
        available: json.req<bool>('available'),
      );

  static Map<String, dynamic> toJson(FareEstimate e) => {
        'category': e.category.wireName,
        'fare': FareJson.toJson(e.fare),
        'pickupEtaSeconds': e.pickupEtaSeconds,
        'tripDistanceKm': e.tripDistanceKm,
        'tripDurationSeconds': e.tripDurationSeconds,
        'available': e.available,
      };
}
