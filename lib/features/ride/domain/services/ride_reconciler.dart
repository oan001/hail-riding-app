import '../entities/ride.dart';
import '../entities/ride_status.dart';

enum ReconcileDecision { apply, ignore, resync }

/// Decides whether an incoming ride snapshot may replace the current one.
///
/// * different ride or older/equal version: ignore (stale or duplicate);
/// * terminal rides never change status again;
/// * a newer version whose status cannot follow the current one means we
///   missed something, so the caller must re-fetch from REST ([resync]);
/// * REST snapshots are [authoritative] and win whenever they are newer.
abstract final class RideReconciler {
  static ReconcileDecision reconcile(
    Ride? current,
    Ride incoming, {
    bool authoritative = false,
  }) {
    if (current == null) return ReconcileDecision.apply;
    if (incoming.id != current.id) return ReconcileDecision.ignore;
    if (incoming.version <= current.version) return ReconcileDecision.ignore;
    if (current.status.isTerminal) {
      return incoming.status == current.status
          ? ReconcileDecision.apply
          : ReconcileDecision.ignore;
    }
    if (authoritative) return ReconcileDecision.apply;
    if (incoming.status == current.status ||
        RideStatusMachine.isReachable(current.status, incoming.status)) {
      return ReconcileDecision.apply;
    }
    return ReconcileDecision.resync;
  }
}
