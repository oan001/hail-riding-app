import '../../../../core/domain/geo_point.dart';
import '../entities/fare_estimate.dart';

abstract interface class BookingRepository {
  Future<List<FareEstimate>> estimateFares({
    required GeoPoint pickup,
    required GeoPoint dropoff,
  });
}
