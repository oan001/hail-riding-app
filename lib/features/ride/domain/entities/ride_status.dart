enum RideStatus {
  requested('requested'),
  searching('searching'),
  driverAssigned('driver_assigned'),
  driverArriving('driver_arriving'),
  driverArrived('driver_arrived'),
  inProgress('in_progress'),
  completed('completed'),
  cancelled('cancelled');

  const RideStatus(this.wireName);

  final String wireName;

  static RideStatus fromWire(String value) => values.firstWhere(
        (s) => s.wireName == value,
        orElse: () => throw FormatException('Unknown ride status: $value'),
      );

  bool get isTerminal => this == completed || this == cancelled;
  bool get isActive => !isTerminal;
  bool get hasDriver =>
      this == driverAssigned ||
      this == driverArriving ||
      this == driverArrived ||
      this == inProgress;
  bool get canBeCancelledByRider =>
      this == requested ||
      this == searching ||
      this == driverAssigned ||
      this == driverArriving ||
      this == driverArrived;
}

enum CancellationReason {
  riderCancelled('rider_cancelled'),
  noDriversAvailable('no_drivers_available'),
  system('system');

  const CancellationReason(this.wireName);

  final String wireName;

  static CancellationReason fromWire(String value) => values.firstWhere(
        (r) => r.wireName == value,
        orElse: () => CancellationReason.system,
      );
}

abstract final class RideStatusMachine {
  static const Map<RideStatus, Set<RideStatus>> transitions = {
    RideStatus.requested: {RideStatus.searching, RideStatus.cancelled},
    RideStatus.searching: {RideStatus.driverAssigned, RideStatus.cancelled},
    RideStatus.driverAssigned: {
      RideStatus.driverArriving,
      RideStatus.driverArrived,
      RideStatus.searching,
      RideStatus.cancelled,
    },
    RideStatus.driverArriving: {
      RideStatus.driverArrived,
      RideStatus.searching,
      RideStatus.cancelled,
    },
    RideStatus.driverArrived: {
      RideStatus.inProgress,
      RideStatus.searching,
      RideStatus.cancelled,
    },
    RideStatus.inProgress: {RideStatus.completed, RideStatus.cancelled},
    RideStatus.completed: {},
    RideStatus.cancelled: {},
  };

  static bool canTransition(RideStatus from, RideStatus to) =>
      transitions[from]!.contains(to);

  /// True when [to] can follow [from] through one or more valid transitions,
  /// e.g. after events were missed while the app was in the background.
  static bool isReachable(RideStatus from, RideStatus to) {
    final seen = <RideStatus>{from};
    final queue = [from];
    while (queue.isNotEmpty) {
      for (final next in transitions[queue.removeLast()]!) {
        if (next == to) return true;
        if (seen.add(next)) queue.add(next);
      }
    }
    return false;
  }
}
