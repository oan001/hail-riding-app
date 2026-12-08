import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:stream_channel/stream_channel.dart';

import '../../../../core/realtime/socket_transport.dart';
import '../../../../core/utils/backoff.dart';
import '../../domain/entities/ride_realtime_event.dart';
import '../../domain/repositories/ride_tracking_repository.dart';
import '../models/ride_json.dart';

/// Protocol (JSON text frames):
///   client -> {type: auth, token} {type: subscribe, rideId} {type: ping}
///   server -> {type: ride.updated, event, ride} {type: driver.location, ...}
///             {type: pong} {type: subscribed} {type: error, code}
///
/// Reconnects with exponential backoff, re-authenticates and re-subscribes
/// after every reconnect, and treats a silent socket (no frames for
/// 2.5 heartbeats) as dead.
class RideSocketClient implements RideTrackingRepository {
  RideSocketClient({
    required SocketTransport transport,
    required Uri url,
    required Future<String?> Function() token,
    Duration heartbeat = const Duration(seconds: 10),
    ExponentialBackoff? backoff,
  })  : _transport = transport,
        _url = url,
        _token = token,
        _heartbeat = heartbeat,
        _backoff = backoff ??
            ExponentialBackoff(
              initial: const Duration(seconds: 1),
              max: const Duration(seconds: 15),
            );

  final SocketTransport _transport;
  final Uri _url;
  final Future<String?> Function() _token;
  final Duration _heartbeat;
  final ExponentialBackoff _backoff;

  final _events = StreamController<RideRealtimeEvent>.broadcast();
  final _status = StreamController<RealtimeConnectionStatus>.broadcast();

  RealtimeConnectionStatus _current = RealtimeConnectionStatus.disconnected;
  StreamChannel<String>? _channel;
  StreamSubscription<String>? _subscription;
  Timer? _reconnectTimer;
  Timer? _heartbeatTimer;
  DateTime _lastFrameAt = DateTime.now();
  String? _rideId;
  bool _paused = false;
  bool _connecting = false;
  int _attempt = 0;
  int _generation = 0;

  @override
  Stream<RideRealtimeEvent> get events => _events.stream;

  @override
  Stream<RealtimeConnectionStatus> get connectionStatus => _status.stream;

  @override
  RealtimeConnectionStatus get currentStatus => _current;

  bool get _wanted => _rideId != null && !_paused;

  @override
  Future<void> track(String rideId) async {
    final changed = _rideId != rideId;
    _rideId = rideId;
    _paused = false;
    if (_channel != null && changed) {
      _send({'type': 'subscribe', 'rideId': rideId});
    } else if (_channel == null) {
      await _connect();
    }
  }

  @override
  Future<void> stop() async {
    _rideId = null;
    await _close();
  }

  @override
  Future<void> pause() async {
    _paused = true;
    await _close();
  }

  @override
  Future<void> resume() async {
    if (!_paused) return;
    _paused = false;
    _attempt = 0;
    await _connect();
  }

  Future<void> dispose() async {
    await stop();
    await _events.close();
    await _status.close();
  }

  Future<void> _connect() async {
    if (!_wanted || _connecting || _channel != null) return;
    _connecting = true;
    _reconnectTimer?.cancel();
    final generation = ++_generation;
    _setStatus(_attempt == 0
        ? RealtimeConnectionStatus.connecting
        : RealtimeConnectionStatus.reconnecting);

    try {
      final channel = await _transport.connect(_url);
      if (generation != _generation || !_wanted) {
        await channel.sink.close();
        return;
      }
      _channel = channel;
      _lastFrameAt = DateTime.now();
      _subscription = channel.stream.listen(
        _onFrame,
        onError: (Object _) => _onDropped(generation),
        onDone: () => _onDropped(generation),
        cancelOnError: true,
      );
      _send({'type': 'auth', 'token': await _token()});
      _send({'type': 'subscribe', 'rideId': _rideId});
      _attempt = 0;
      _startHeartbeat(generation);
      _setStatus(RealtimeConnectionStatus.connected);
    } catch (e) {
      debugPrint('socket connect failed: $e');
      if (generation == _generation) _scheduleReconnect();
    } finally {
      _connecting = false;
    }
  }

  void _onFrame(String raw) {
    _lastFrameAt = DateTime.now();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final event = RideEventJson.fromJson(Map<String, dynamic>.from(decoded));
      if (event != null && !_events.isClosed) _events.add(event);
    } catch (e) {
      debugPrint('ignored malformed socket frame: $e');
    }
  }

  void _onDropped(int generation) {
    if (generation != _generation) return;
    _teardownChannel();
    if (_wanted) _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _setStatus(RealtimeConnectionStatus.reconnecting);
    final delay = _backoff.delayFor(_attempt++);
    _reconnectTimer = Timer(delay, _connect);
  }

  void _startHeartbeat(int generation) {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeat, (_) {
      final silentFor = DateTime.now().difference(_lastFrameAt);
      if (silentFor > _heartbeat * 2.5) {
        debugPrint('socket silent for $silentFor, reconnecting');
        _channel?.sink.close();
        _onDropped(generation);
      } else {
        _send({'type': 'ping'});
      }
    });
  }

  void _send(Map<String, dynamic> message) {
    try {
      _channel?.sink.add(jsonEncode(message));
    } catch (e) {
      debugPrint('socket send failed: $e');
    }
  }

  Future<void> _close() async {
    _generation++;
    _reconnectTimer?.cancel();
    final channel = _channel;
    _teardownChannel();
    await channel?.sink.close();
    _attempt = 0;
    _setStatus(RealtimeConnectionStatus.disconnected);
  }

  void _teardownChannel() {
    _heartbeatTimer?.cancel();
    _subscription?.cancel();
    _subscription = null;
    _channel = null;
  }

  void _setStatus(RealtimeConnectionStatus status) {
    if (_current == status) return;
    _current = status;
    if (!_status.isClosed) _status.add(status);
  }
}
