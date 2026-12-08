import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:stream_channel/stream_channel.dart';
import 'package:uuid/uuid.dart';

import '../core/data/shared_json.dart';
import '../core/domain/fare_breakdown.dart';
import '../core/domain/geo_point.dart';
import '../core/domain/place.dart';
import '../core/domain/ride_category.dart';
import '../features/booking/data/models/fare_estimate_json.dart';
import '../features/booking/domain/entities/fare_estimate.dart';
import '../features/booking/domain/services/fare_calculator.dart';
import '../features/booking/domain/services/route_estimator.dart';
import '../features/home/data/driver_repository_impl.dart';
import '../features/home/domain/nearby_drivers.dart';
import '../features/ride/data/models/ride_json.dart';
import '../features/ride/domain/entities/driver.dart';
import '../features/ride/domain/entities/ride.dart';
import '../features/ride/domain/entities/ride_realtime_event.dart';
import '../features/ride/domain/entities/ride_status.dart';
import 'simulation_settings.dart';

class MockHttpRequest {
  const MockHttpRequest({
    required this.method,
    required this.path,
    this.query = const {},
    this.headers = const {},
    this.body,
  });

  final String method;
  final String path;
  final Map<String, String> query;
  final Map<String, dynamic> headers;
  final Object? body;

  String? header(String name) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == name.toLowerCase()) {
        final v = entry.value;
        return v is List ? v.join(',') : v?.toString();
      }
    }
    return null;
  }
}

class MockHttpResponse {
  const MockHttpResponse(this.statusCode, this.body);

  final int statusCode;
  final Map<String, dynamic> body;
}

/// In-process stand-in for the ride backend: REST endpoints, a WebSocket-style
/// event feed and a scripted ride lifecycle. It enforces the same rules a real
/// server would (auth, idempotency, one active ride, cancellation conflicts).
class MockRideServer {
  MockRideServer({
    SimulationSettings? settings,
    this.autoSimulate = true,
    this.stepInterval = const Duration(seconds: 1),
    Random? random,
    this.fareCalculator = const FareCalculator(),
    this.routeEstimator = const RouteEstimator(),
  })  : settings = settings ?? SimulationSettings(),
        _random = random ?? Random() {
    this.settings.addListener(_onSettingsChanged);
  }

  final SimulationSettings settings;
  final bool autoSimulate;
  final Duration stepInterval;
  final FareCalculator fareCalculator;
  final RouteEstimator routeEstimator;
  final Random _random;
  final _uuid = const Uuid();

  final _tokens = <String>{};
  final _rides = <String, _RideRecord>{};
  final _createKeys = <String, String>{};
  final _connections = <_Connection>[];
  bool _wasOffline = false;

  Iterable<Ride> get rides => _rides.values.map((r) => r.toRide());

  // ---------------------------------------------------------------- HTTP

  MockHttpResponse handle(MockHttpRequest request) {
    final segments =
        Uri.parse(request.path).pathSegments.where((s) => s.isNotEmpty).toList();
    final method = request.method.toUpperCase();

    if (method == 'POST' && request.path == '/api/auth/session') {
      return _createSession();
    }
    if (!_isAuthorized(request)) {
      return _error(401, 'unauthorized', 'Missing or expired access token.');
    }
    if (settings.consumeFailure()) {
      return _error(503, 'service_unavailable', 'Simulated server outage.');
    }
    if (settings.consumeMalformed()) {
      return const MockHttpResponse(200, {'status': 'ok', 'data': null});
    }

    try {
      return switch ((method, segments)) {
        ('POST', ['api', 'rides', 'estimate']) => _estimate(request),
        ('POST', ['api', 'rides']) => _createRide(request),
        ('GET', ['api', 'rides', final id]) => _getRide(id),
        ('POST', ['api', 'rides', final id, 'cancel']) => _cancelRide(id),
        ('GET', ['api', 'drivers', 'nearby']) => _nearbyDrivers(request),
        _ => _error(404, 'not_found', 'No route for $method ${request.path}'),
      };
    } on FormatException catch (e) {
      return _error(422, 'invalid_request', e.message);
    }
  }

  MockHttpResponse _createSession() {
    final token = 'mock_${_uuid.v4()}';
    _tokens.add(token);
    return MockHttpResponse(200, {
      'accessToken': token,
      'tokenType': 'Bearer',
      'expiresIn': 3600,
    });
  }

  bool _isAuthorized(MockHttpRequest request) {
    final header = request.header('authorization');
    if (header == null || !header.startsWith('Bearer ')) return false;
    return _tokens.contains(header.substring(7));
  }

  void expireTokens() => _tokens.clear();

  MockHttpResponse _estimate(MockHttpRequest request) {
    final body = _jsonBody(request);
    final pickup = GeoPointJson.fromJson(_map(body['pickup']));
    final dropoff = GeoPointJson.fromJson(_map(body['dropoff']));
    final route = routeEstimator.estimate(pickup, dropoff);

    final estimates = [
      for (final category in RideCategory.values)
        FareEstimate(
          category: category,
          fare: fareCalculator.calculate(
            category: category,
            distanceKm: route.distanceKm,
            durationSeconds: route.durationSeconds,
          ),
          pickupEtaSeconds: _pickupEta(category),
          tripDistanceKm: route.distanceKm,
          tripDurationSeconds: route.durationSeconds,
          available: true,
        ),
    ];
    return MockHttpResponse(200, {
      'estimates': estimates.map(FareEstimateJson.toJson).toList(),
    });
  }

  MockHttpResponse _createRide(MockHttpRequest request) {
    final key = request.header('idempotency-key');
    if (key == null || key.isEmpty) {
      return _error(400, 'idempotency_key_required',
          'Idempotency-Key header is required.');
    }
    final replayId = _createKeys[key];
    if (replayId != null) {
      return MockHttpResponse(200, {'ride': _rideJson(_rides[replayId]!)});
    }

    final active = _rides.values.where((r) => r.status.isActive);
    if (active.isNotEmpty) {
      return _error(409, 'active_ride_exists', 'You already have an active ride.',
          details: {'rideId': active.first.id});
    }

    final body = _jsonBody(request);
    final pickup = PlaceJson.fromJson(_map(body['pickup']));
    final dropoff = PlaceJson.fromJson(_map(body['dropoff']));
    final category = RideCategory.fromWire(body['category'] as String? ?? '');
    final route = routeEstimator.estimate(pickup.location, dropoff.location);
    final now = DateTime.now();

    final record = _RideRecord(
      id: 'ride_${_uuid.v4().substring(0, 8)}',
      category: category,
      pickup: pickup,
      dropoff: dropoff,
      estimatedFare: fareCalculator.calculate(
        category: category,
        distanceKm: route.distanceKm,
        durationSeconds: route.durationSeconds,
      ),
      tripDistanceKm: route.distanceKm,
      tripDurationSeconds: route.durationSeconds,
      createdAt: now,
    );
    _rides[record.id] = record;
    _createKeys[key] = record.id;
    if (autoSimulate) unawaited(_simulate(record));
    return MockHttpResponse(201, {'ride': _rideJson(record)});
  }

  MockHttpResponse _getRide(String id) {
    final record = _rides[id];
    if (record == null) return _error(404, 'ride_not_found', 'Ride not found.');
    return MockHttpResponse(200, {'ride': _rideJson(record)});
  }

  MockHttpResponse _cancelRide(String id) {
    final record = _rides[id];
    if (record == null) return _error(404, 'ride_not_found', 'Ride not found.');
    switch (record.status) {
      case RideStatus.completed:
        return _error(409, 'ride_already_completed',
            "This ride is already completed and can't be cancelled.");
      case RideStatus.inProgress:
        return _error(409, 'ride_in_progress',
            "Your trip has started and can't be cancelled from the app.");
      case RideStatus.cancelled:
        return MockHttpResponse(200, {'ride': _rideJson(record)});
      default:
        record.cancellationReason = CancellationReason.riderCancelled;
        record.clearDriver();
        _transition(record, RideStatus.cancelled, 'ride_cancelled');
        return MockHttpResponse(200, {'ride': _rideJson(record)});
    }
  }

  MockHttpResponse _nearbyDrivers(MockHttpRequest request) {
    final lat = double.tryParse(request.query['lat'] ?? '');
    final lng = double.tryParse(request.query['lng'] ?? '');
    if (lat == null || lng == null) {
      throw const FormatException('lat and lng query parameters are required');
    }
    final center = GeoPoint(lat, lng);
    final drivers = List.generate(6, (i) {
      final location = _offset(center, 0.3 + _random.nextDouble() * 2.2);
      return NearbyDriver(
        id: 'nd_$i',
        location: location,
        heading: _random.nextDouble() * 360,
        category: RideCategory.values[_random.nextInt(RideCategory.values.length)],
        etaSeconds: (location.distanceKmTo(center) / 20 * 3600).round() + 60,
      );
    });
    return MockHttpResponse(200, {
      'drivers': drivers.map(NearbyDriverJson.toJson).toList(),
    });
  }

  // ------------------------------------------------------------ WebSocket

  StreamChannel<String> openSocket() {
    if (settings.offline) {
      throw const SocketException('Simulated: network is unreachable');
    }
    final controller = StreamChannelController<String>();
    final connection = _Connection(controller.local);
    _connections.add(connection);
    controller.local.stream.listen(
      (frame) => _onSocketFrame(connection, frame),
      onDone: () => _connections.remove(connection),
    );
    return controller.foreign;
  }

  void _onSocketFrame(_Connection connection, String frame) {
    final Map<String, dynamic> message;
    try {
      message = Map<String, dynamic>.from(jsonDecode(frame) as Map);
    } catch (_) {
      return connection.send({'type': 'error', 'code': 'bad_frame'});
    }
    switch (message['type']) {
      case 'auth':
        connection.authenticated = _tokens.contains(message['token']);
        connection.send(connection.authenticated
            ? {'type': 'auth_ok'}
            : {'type': 'error', 'code': 'unauthorized'});
      case 'subscribe':
        final id = message['rideId'];
        final record = _rides[id];
        if (!connection.authenticated || record == null) {
          return connection.send({'type': 'error', 'code': 'subscribe_failed'});
        }
        connection.rideIds
          ..clear()
          ..add(record.id);
        connection.send({'type': 'subscribed', 'rideId': record.id});
        connection.send(RideEventJson.toJson(
          RideUpdatedEvent(event: 'snapshot', ride: record.toRide()),
        ));
      case 'ping':
        connection.send({'type': 'pong'});
    }
  }

  void _onSettingsChanged() {
    if (settings.offline && !_wasOffline) {
      for (final c in List.of(_connections)) {
        c.close();
      }
      _connections.clear();
    }
    _wasOffline = settings.offline;
  }

  void _broadcast(String rideId, RideRealtimeEvent event) {
    final frame = RideEventJson.toJson(event);
    for (final c in _connections) {
      if (c.authenticated && c.rideIds.contains(rideId)) c.send(frame);
    }
  }

  // ---------------------------------------------------- Ride lifecycle API

  void _transition(_RideRecord record, RideStatus status, String event) {
    record
      ..status = status
      ..version += 1
      ..updatedAt = DateTime.now();
    if (status.isTerminal) record.simulation?.cancelled = true;
    _broadcast(record.id, RideUpdatedEvent(event: event, ride: record.toRide()));
  }

  void startSearching(String rideId) =>
      _transition(_rides[rideId]!, RideStatus.searching, 'searching');

  void assignDriver(String rideId, {GeoPoint? at}) {
    final record = _rides[rideId]!;
    final start = at ?? _offset(record.pickup.location, 1.2 + _random.nextDouble());
    record
      ..driver = _drivers[_random.nextInt(_drivers.length)]
      ..driverLocation = start
      ..driverHeading = start.bearingTo(record.pickup.location)
      ..driverEtaSeconds = _etaSeconds(start, record.pickup.location);
    _transition(record, RideStatus.driverAssigned, 'driver_assigned');
  }

  void setStatus(String rideId, RideStatus status, String event) =>
      _transition(_rides[rideId]!, status, event);

  void moveDriver(String rideId, GeoPoint location, {GeoPoint? towards}) {
    final record = _rides[rideId]!;
    final target = towards ??
        (record.status == RideStatus.inProgress
            ? record.dropoff.location
            : record.pickup.location);
    record
      ..driverHeading = (record.driverLocation ?? location).bearingTo(location)
      ..driverLocation = location
      ..driverEtaSeconds = _etaSeconds(location, target)
      ..locationSequence += 1;
    _broadcast(
      rideId,
      DriverLocationEvent(
        rideId: rideId,
        location: location,
        sequence: record.locationSequence,
        heading: record.driverHeading,
        etaSeconds: record.driverEtaSeconds,
      ),
    );
  }

  void driverCancels(String rideId) {
    final record = _rides[rideId]!;
    record.clearDriver();
    _transition(record, RideStatus.searching, 'driver_cancelled');
  }

  void completeRide(String rideId) {
    final record = _rides[rideId]!;
    final actualKm = record.tripDistanceKm * (0.95 + _random.nextDouble() * 0.15);
    final actualSeconds =
        (record.tripDurationSeconds * (0.9 + _random.nextDouble() * 0.3)).round();
    record
      ..finalFare = fareCalculator.calculate(
        category: record.category,
        distanceKm: actualKm,
        durationSeconds: actualSeconds,
      )
      ..tripDistanceKm = (actualKm * 10).round() / 10
      ..tripDurationSeconds = actualSeconds
      ..driverLocation = record.dropoff.location
      ..driverEtaSeconds = 0;
    _transition(record, RideStatus.completed, 'ride_completed');
  }

  // ------------------------------------------------------------ Simulation

  Future<void> _simulate(_RideRecord record) async {
    final token = record.simulation = _SimulationToken();
    bool alive() => !token.cancelled && record.status.isActive;
    Future<bool> wait(double steps) async {
      final ms = stepInterval.inMilliseconds * steps / settings.speed;
      await Future<void>.delayed(Duration(milliseconds: ms.round()));
      return alive();
    }

    if (!await wait(1)) return;
    startSearching(record.id);

    while (true) {
      if (!await wait(3.5)) return;
      if (settings.consumeNoDrivers()) {
        record.cancellationReason = CancellationReason.noDriversAvailable;
        return _transition(record, RideStatus.cancelled, 'no_drivers_available');
      }
      assignDriver(record.id);
      if (!await wait(1)) return;
      setStatus(record.id, RideStatus.driverArriving, 'driver_arriving');

      final cancelAt = settings.consumeDriverCancels() ? 4 : -1;
      final approach = samplePath(
        routeWaypoints(record.driverLocation!, record.pickup.location),
        12,
      );
      var cancelled = false;
      for (var i = 1; i < approach.length; i++) {
        if (!await wait(1)) return;
        if (i == cancelAt) {
          driverCancels(record.id);
          cancelled = true;
          break;
        }
        if (!settings.gpsPaused) moveDriver(record.id, approach[i]);
      }
      if (!cancelled) break;
    }

    setStatus(record.id, RideStatus.driverArrived, 'driver_arrived');
    if (!await wait(4)) return;
    setStatus(record.id, RideStatus.inProgress, 'ride_started');

    final trip = samplePath(
      routeWaypoints(record.pickup.location, record.dropoff.location),
      16,
    );
    for (var i = 1; i < trip.length; i++) {
      if (!await wait(1)) return;
      if (!settings.gpsPaused) {
        moveDriver(record.id, trip[i], towards: record.dropoff.location);
      }
    }
    if (!await wait(1)) return;
    completeRide(record.id);
  }

  // --------------------------------------------------------------- Helpers

  Map<String, dynamic> _rideJson(_RideRecord record) =>
      RideJson.toJson(record.toRide());

  Map<String, dynamic> _jsonBody(MockHttpRequest request) {
    final body = request.body;
    if (body is Map) return Map<String, dynamic>.from(body);
    throw const FormatException('Request body must be a JSON object');
  }

  Map<String, dynamic> _map(Object? value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    throw const FormatException('Expected a JSON object');
  }

  MockHttpResponse _error(
    int status,
    String code,
    String message, {
    Map<String, dynamic> details = const {},
  }) =>
      MockHttpResponse(status, {
        'error': {'code': code, 'message': message, 'details': details},
      });

  int _pickupEta(RideCategory category) {
    final base = category == RideCategory.bike ? 90 : 150;
    return base + _random.nextInt(300);
  }

  int _etaSeconds(GeoPoint from, GeoPoint to) =>
      max(30, (from.distanceKmTo(to) * 1.3 / 22 * 3600).round());

  GeoPoint _offset(GeoPoint origin, double km) {
    final angle = _random.nextDouble() * 2 * pi;
    final dLat = km / 111 * cos(angle);
    final dLng = km / (111 * cos(origin.latitude * pi / 180)) * sin(angle);
    return GeoPoint(origin.latitude + dLat, origin.longitude + dLng);
  }

  void dispose() {
    settings.removeListener(_onSettingsChanged);
    for (final r in _rides.values) {
      r.simulation?.cancelled = true;
    }
    for (final c in _connections) {
      c.close();
    }
    _connections.clear();
  }

  static const _drivers = [
    Driver(
      id: 'drv_101',
      name: 'Imran Qureshi',
      rating: 4.9,
      totalTrips: 2140,
      phone: '+92 3XX XXX 1101',
      vehicle: Vehicle(
          make: 'Toyota', model: 'Corolla', color: 'White', plate: 'BKX-472'),
    ),
    Driver(
      id: 'drv_102',
      name: 'Sana Malik',
      rating: 4.8,
      totalTrips: 1312,
      phone: '+92 3XX XXX 1102',
      vehicle: Vehicle(
          make: 'Honda', model: 'City', color: 'Silver', plate: 'AFR-915'),
    ),
    Driver(
      id: 'drv_103',
      name: 'Ahmed Raza',
      rating: 4.7,
      totalTrips: 860,
      phone: '+92 3XX XXX 1103',
      vehicle: Vehicle(
          make: 'Suzuki', model: 'Cultus', color: 'Grey', plate: 'LEA-208'),
    ),
  ];
}

class _SimulationToken {
  bool cancelled = false;
}

class _Connection {
  _Connection(this._channel);

  final StreamChannel<String> _channel;
  final rideIds = <String>{};
  bool authenticated = false;
  bool _closed = false;

  void send(Map<String, dynamic> message) {
    if (_closed) return;
    _channel.sink.add(jsonEncode(message));
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _channel.sink.close();
  }
}

class _RideRecord {
  _RideRecord({
    required this.id,
    required this.category,
    required this.pickup,
    required this.dropoff,
    required this.estimatedFare,
    required this.tripDistanceKm,
    required this.tripDurationSeconds,
    required this.createdAt,
  }) : updatedAt = createdAt;

  final String id;
  final RideCategory category;
  final Place pickup;
  final Place dropoff;
  final FareBreakdown estimatedFare;
  final DateTime createdAt;
  double tripDistanceKm;
  int tripDurationSeconds;
  int version = 1;
  RideStatus status = RideStatus.requested;
  FareBreakdown? finalFare;
  Driver? driver;
  GeoPoint? driverLocation;
  double? driverHeading;
  int? driverEtaSeconds;
  int locationSequence = 0;
  CancellationReason? cancellationReason;
  DateTime updatedAt;
  _SimulationToken? simulation;

  void clearDriver() {
    driver = null;
    driverLocation = null;
    driverHeading = null;
    driverEtaSeconds = null;
  }

  Ride toRide() => Ride(
        id: id,
        version: version,
        status: status,
        category: category,
        pickup: pickup,
        dropoff: dropoff,
        estimatedFare: estimatedFare,
        finalFare: finalFare,
        tripDistanceKm: tripDistanceKm,
        tripDurationSeconds: tripDurationSeconds,
        driver: driver,
        driverLocation: driverLocation,
        driverHeading: driverHeading,
        driverEtaSeconds: driverEtaSeconds,
        cancellationReason: cancellationReason,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
}
