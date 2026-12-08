import 'dart:async';

import '../core/connectivity/connectivity_service.dart';
import 'simulation_settings.dart';

/// Device connectivity, but also offline while the simulation's
/// "No internet" switch is on.
class SimulatedConnectivityService implements ConnectivityService {
  SimulatedConnectivityService(this._device, this._settings);

  final ConnectivityService _device;
  final SimulationSettings _settings;

  @override
  Future<bool> isOnline() async =>
      !_settings.offline && await _device.isOnline();

  @override
  Stream<bool> get onStatusChange {
    late StreamController<bool> controller;
    StreamSubscription<bool>? deviceSub;
    var deviceOnline = true;

    void emit() => controller.add(deviceOnline && !_settings.offline);

    controller = StreamController<bool>(
      onListen: () async {
        deviceOnline = await _device.isOnline();
        emit();
        deviceSub = _device.onStatusChange.listen((online) {
          deviceOnline = online;
          emit();
        });
        _settings.addListener(emit);
      },
      onCancel: () async {
        _settings.removeListener(emit);
        await deviceSub?.cancel();
      },
    );
    return controller.stream.distinct();
  }
}
