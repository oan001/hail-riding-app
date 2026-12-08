import '../domain/fare_breakdown.dart';
import '../domain/geo_point.dart';
import '../domain/place.dart';
import '../utils/json_reader.dart';

abstract final class GeoPointJson {
  static GeoPoint fromJson(Map<String, dynamic> json) =>
      GeoPoint(json.reqDouble('lat'), json.reqDouble('lng'));

  static Map<String, dynamic> toJson(GeoPoint p) =>
      {'lat': p.latitude, 'lng': p.longitude};
}

abstract final class PlaceJson {
  static Place fromJson(Map<String, dynamic> json) => Place(
        id: json.req<String>('id'),
        name: json.req<String>('name'),
        address: json.req<String>('address'),
        location: GeoPointJson.fromJson(json.reqMap('location')),
      );

  static Map<String, dynamic> toJson(Place p) => {
        'id': p.id,
        'name': p.name,
        'address': p.address,
        'location': GeoPointJson.toJson(p.location),
      };
}

abstract final class FareJson {
  static FareBreakdown fromJson(Map<String, dynamic> json) => FareBreakdown(
        baseFare: json.reqDouble('baseFare'),
        distanceFare: json.reqDouble('distanceFare'),
        timeFare: json.reqDouble('timeFare'),
        bookingFee: json.reqDouble('bookingFee'),
        surgeMultiplier: json.reqDouble('surgeMultiplier'),
        minimumFareApplied: json.req<bool>('minimumFareApplied'),
        total: json.reqDouble('total'),
        currency: json.req<String>('currency'),
      );

  static Map<String, dynamic> toJson(FareBreakdown f) => {
        'baseFare': f.baseFare,
        'distanceFare': f.distanceFare,
        'timeFare': f.timeFare,
        'bookingFee': f.bookingFee,
        'surgeMultiplier': f.surgeMultiplier,
        'minimumFareApplied': f.minimumFareApplied,
        'total': f.total,
        'currency': f.currency,
      };
}
