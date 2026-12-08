import 'package:flutter_test/flutter_test.dart';
import 'package:hail_riding/features/ride/domain/entities/ride_status.dart';
import 'package:hail_riding/features/ride/domain/services/ride_reconciler.dart';

import '../../helpers/fakes.dart';

void main() {
  group('RideStatusMachine', () {
    test('allows the happy-path lifecycle step by step', () {
      const path = [
        RideStatus.requested,
        RideStatus.searching,
        RideStatus.driverAssigned,
        RideStatus.driverArriving,
        RideStatus.driverArrived,
        RideStatus.inProgress,
        RideStatus.completed,
      ];
      for (var i = 0; i < path.length - 1; i++) {
        expect(RideStatusMachine.canTransition(path[i], path[i + 1]), isTrue,
            reason: '${path[i]} -> ${path[i + 1]}');
      }
    });

    test('lets a driver cancellation send the ride back to searching', () {
      expect(RideStatusMachine.canTransition(
          RideStatus.driverArriving, RideStatus.searching), isTrue);
    });

    test('never leaves a terminal state', () {
      for (final to in RideStatus.values) {
        expect(RideStatusMachine.canTransition(RideStatus.completed, to), isFalse);
        expect(RideStatusMachine.canTransition(RideStatus.cancelled, to), isFalse);
      }
    });

    test('rejects skipping backwards', () {
      expect(RideStatusMachine.canTransition(
          RideStatus.inProgress, RideStatus.driverArriving), isFalse);
      expect(RideStatusMachine.isReachable(
          RideStatus.inProgress, RideStatus.searching), isFalse);
    });

    test('treats missed intermediate states as reachable', () {
      expect(RideStatusMachine.isReachable(
          RideStatus.searching, RideStatus.inProgress), isTrue);
    });

    test('only allows rider cancellation before the trip starts', () {
      expect(RideStatus.driverArrived.canBeCancelledByRider, isTrue);
      expect(RideStatus.inProgress.canBeCancelledByRider, isFalse);
      expect(RideStatus.completed.canBeCancelledByRider, isFalse);
    });

    test('maps wire names both ways and rejects unknown values', () {
      for (final s in RideStatus.values) {
        expect(RideStatus.fromWire(s.wireName), s);
      }
      expect(() => RideStatus.fromWire('teleported'), throwsFormatException);
    });
  });

  group('RideReconciler', () {
    final current = buildRide(version: 3, status: RideStatus.driverAssigned);

    test('applies newer snapshots that follow the lifecycle', () {
      final next = buildRide(version: 4, status: RideStatus.driverArriving);
      expect(RideReconciler.reconcile(current, next), ReconcileDecision.apply);
    });

    test('ignores stale and duplicate versions', () {
      expect(RideReconciler.reconcile(current, buildRide(version: 3)),
          ReconcileDecision.ignore);
      expect(
        RideReconciler.reconcile(
            current, buildRide(version: 2, status: RideStatus.searching)),
        ReconcileDecision.ignore,
      );
    });

    test('ignores snapshots for other rides', () {
      final other = buildRide(id: 'other', version: 9, status: RideStatus.completed);
      expect(RideReconciler.reconcile(current, other), ReconcileDecision.ignore);
    });

    test('asks for a resync when a newer status cannot follow the current one', () {
      final trip = buildRide(version: 5, status: RideStatus.inProgress);
      final odd = buildRide(version: 6, status: RideStatus.searching);
      expect(RideReconciler.reconcile(trip, odd), ReconcileDecision.resync);
      expect(RideReconciler.reconcile(trip, odd, authoritative: true),
          ReconcileDecision.apply);
    });

    test('keeps terminal rides terminal', () {
      final done = buildRide(version: 7, status: RideStatus.completed);
      final cancelled = buildRide(version: 8, status: RideStatus.cancelled);
      expect(RideReconciler.reconcile(done, cancelled, authoritative: true),
          ReconcileDecision.ignore);
    });
  });
}
