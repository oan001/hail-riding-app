import 'package:flutter/foundation.dart';

/// Fault-injection switches for the mock backend, driven from the in-app
/// simulation panel so every edge case can be demonstrated on demand.
class SimulationSettings extends ChangeNotifier {
  bool offline = false;
  bool gpsPaused = false;
  bool driverCancelsNextRide = false;
  bool noDriversNextRide = false;
  bool serverOutage = false;
  bool malformedNextResponse = false;
  int failNextRequests = 0;
  Duration latency = const Duration(milliseconds: 350);
  double speed = 1.0;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  bool consumeDriverCancels() => _consume(
        () => driverCancelsNextRide,
        () => driverCancelsNextRide = false,
      );

  bool consumeNoDrivers() =>
      _consume(() => noDriversNextRide, () => noDriversNextRide = false);

  bool consumeMalformed() =>
      _consume(() => malformedNextResponse, () => malformedNextResponse = false);

  bool consumeFailure() {
    if (serverOutage) return true;
    return _consume(() => failNextRequests > 0, () => failNextRequests--);
  }

  bool _consume(bool Function() read, VoidCallback reset) {
    if (!read()) return false;
    reset();
    notifyListeners();
    return true;
  }
}
