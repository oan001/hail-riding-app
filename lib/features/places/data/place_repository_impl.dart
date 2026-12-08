import '../../../core/domain/geo_point.dart';
import '../../../core/domain/place.dart';
import '../domain/place_repository.dart';

/// Offline place catalog standing in for a geocoding / places API and the
/// device GPS (which would need `geolocator` and location permissions).
class LocalPlaceRepository implements PlaceRepository {
  const LocalPlaceRepository({this.latency = const Duration(milliseconds: 250)});

  final Duration latency;

  static const currentLocationPlace = Place(
    id: 'current',
    name: 'Current location',
    address: 'Shahrah-e-Faisal, Karachi',
    location: GeoPoint(24.8615, 67.0730),
  );

  static const catalog = <Place>[
    Place(
      id: 'khi-airport',
      name: 'Jinnah International Airport',
      address: 'Airport Road, Karachi',
      location: GeoPoint(24.9008, 67.1681),
    ),
    Place(
      id: 'dolmen-clifton',
      name: 'Dolmen Mall Clifton',
      address: 'Block 4, Clifton, Karachi',
      location: GeoPoint(24.8022, 67.0300),
    ),
    Place(
      id: 'sea-view',
      name: 'Sea View Beach',
      address: 'Clifton Beach, Karachi',
      location: GeoPoint(24.7930, 67.0430),
    ),
    Place(
      id: 'port-grand',
      name: 'Port Grand',
      address: 'Native Jetty Bridge, Karachi',
      location: GeoPoint(24.8400, 66.9860),
    ),
    Place(
      id: 'mazar-e-quaid',
      name: 'Mazar-e-Quaid',
      address: 'M.A. Jinnah Road, Karachi',
      location: GeoPoint(24.8753, 67.0409),
    ),
    Place(
      id: 'lucky-one',
      name: 'Lucky One Mall',
      address: 'Rashid Minhas Road, Karachi',
      location: GeoPoint(24.9327, 67.0870),
    ),
    Place(
      id: 'ku',
      name: 'University of Karachi',
      address: 'University Road, Karachi',
      location: GeoPoint(24.9420, 67.1150),
    ),
    Place(
      id: 'frere-hall',
      name: 'Frere Hall',
      address: 'Fatima Jinnah Road, Karachi',
      location: GeoPoint(24.8475, 67.0329),
    ),
    Place(
      id: 'do-darya',
      name: 'Do Darya',
      address: 'Phase 8, DHA, Karachi',
      location: GeoPoint(24.7840, 67.0700),
    ),
    Place(
      id: 'national-stadium',
      name: 'National Stadium',
      address: 'Stadium Road, Karachi',
      location: GeoPoint(24.8955, 67.0650),
    ),
    Place(
      id: 'tariq-road',
      name: 'Tariq Road',
      address: 'PECHS, Karachi',
      location: GeoPoint(24.8710, 67.0590),
    ),
    Place(
      id: 'ii-chundrigar',
      name: 'I.I. Chundrigar Road',
      address: 'Saddar, Karachi',
      location: GeoPoint(24.8480, 67.0080),
    ),
  ];

  @override
  Future<List<Place>> search(String query) async {
    await Future<void>.delayed(latency);
    final q = query.toLowerCase();
    if (q.isEmpty) return catalog;
    return catalog
        .where((p) =>
            p.name.toLowerCase().contains(q) ||
            p.address.toLowerCase().contains(q))
        .toList();
  }

  @override
  Future<Place> currentLocation() async {
    await Future<void>.delayed(latency);
    return currentLocationPlace;
  }
}
