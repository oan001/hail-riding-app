import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/ride.dart';
import '../../domain/entities/ride_realtime_event.dart';
import '../../domain/entities/ride_status.dart';
import '../../domain/repositories/active_ride_store.dart';
import '../../domain/repositories/ride_tracking_repository.dart';
import '../../domain/services/ride_reconciler.dart';
import '../../domain/usecases/ride_usecases.dart';

part 'active_ride_event.dart';
part 'active_ride_state.dart';

/// Single owner of the rider's current ride. Every source of truth (socket
/// snapshots, location pings, REST refreshes, cancel responses) goes through
/// [RideReconciler], so out-of-order or duplicate updates can't regress state.
class ActiveRideBloc extends Bloc<ActiveRideEvent, ActiveRideState> {
  ActiveRideBloc({
    required RideTrackingRepository tracking,
    required GetRide getRide,
    required CancelRide cancelRide,
    required ActiveRideStore store,
    Duration locationStaleAfter = const Duration(seconds: 10),
    Duration watchdogInterval = const Duration(seconds: 2),
    DateTime Function()? clock,
    Uuid uuid = const Uuid(),
  })  : _tracking = tracking,
        _getRide = getRide,
        _cancelRide = cancelRide,
        _store = store,
        _staleAfter = locationStaleAfter,
        _watchdogInterval = watchdogInterval,
        _clock = clock ?? DateTime.now,
        _uuid = uuid,
        super(const ActiveRideState()) {
    on<ActiveRideStarted>(_onStarted);
    on<_RealtimeEventReceived>(_onRealtimeEvent, transformer: sequential());
    on<_ConnectionChanged>(_onConnectionChanged);
    on<ActiveRideRefreshRequested>(_onRefresh, transformer: droppable());
    on<ActiveRideCancelRequested>(_onCancel, transformer: droppable());
    on<ActiveRideSummaryDismissed>(_onSummaryDismissed);
    on<ActiveRideNoticeConsumed>(
      (_, emit) => emit(state.copyWith(clearNotice: true)),
    );
    on<ActiveRideAppLifecycleChanged>(_onLifecycleChanged);
    on<ActiveRideLocationWatchdogTicked>(_onWatchdog);

    _eventsSub = _tracking.events.listen((e) => add(_RealtimeEventReceived(e)));
    _statusSub = _tracking.connectionStatus.listen((s) => add(_ConnectionChanged(s)));
  }

  final RideTrackingRepository _tracking;
  final GetRide _getRide;
  final CancelRide _cancelRide;
  final ActiveRideStore _store;
  final Duration _staleAfter;
  final Duration _watchdogInterval;
  final DateTime Function() _clock;
  final Uuid _uuid;

  late final StreamSubscription<RideRealtimeEvent> _eventsSub;
  late final StreamSubscription<RealtimeConnectionStatus> _statusSub;
  Timer? _watchdog;
  DateTime _lastLocationAt = DateTime.now();
  DateTime? _lastStaleRefreshAt;
  int _lastLocationSequence = -1;
  String? _cancelKey;
  int _noticeId = 0;

  Future<void> _onStarted(ActiveRideStarted event, Emitter<ActiveRideState> emit) async {
    if (state.ride?.id == event.ride.id) return;
    _lastLocationAt = _clock();
    _lastLocationSequence = -1;
    _cancelKey = null;
    emit(ActiveRideState(ride: event.ride, connection: _tracking.currentStatus));
    if (event.ride.status.isTerminal) return;
    await _store.save(event.ride.id);
    await _tracking.track(event.ride.id);
    _watchdog?.cancel();
    _watchdog = Timer.periodic(
      _watchdogInterval,
      (_) => add(const ActiveRideLocationWatchdogTicked()),
    );
  }

  Future<void> _onRealtimeEvent(
    _RealtimeEventReceived event,
    Emitter<ActiveRideState> emit,
  ) async {
    final ride = state.ride;
    if (ride == null || event.event.rideId != ride.id) return;
    switch (event.event) {
      case RideUpdatedEvent(ride: final incoming):
        await _apply(incoming, emit);
      case final DriverLocationEvent location:
        _applyLocation(location, emit);
    }
  }

  Future<void> _apply(
    Ride incoming,
    Emitter<ActiveRideState> emit, {
    bool authoritative = false,
  }) async {
    final current = state.ride;
    if (current == null) return;

    switch (RideReconciler.reconcile(current, incoming, authoritative: authoritative)) {
      case ReconcileDecision.ignore:
        _patchLocationFromSnapshot(current, incoming, emit);
        return;
      case ReconcileDecision.resync:
        add(const ActiveRideRefreshRequested());
        return;
      case ReconcileDecision.apply:
        break;
    }

    final driverChanged = incoming.driver?.id != current.driver?.id;
    if (driverChanged) _lastLocationSequence = -1;
    if (driverChanged || incoming.status != current.status) {
      _lastLocationAt = _clock();
      _lastStaleRefreshAt = null;
    }

    if (incoming.status == RideStatus.cancelled &&
        incoming.cancellationReason == CancellationReason.riderCancelled) {
      await _endTracking();
      emit(ActiveRideState(
        connection: state.connection,
        notice: _notice('Your ride has been cancelled.'),
      ));
      return;
    }

    final driverCancelled =
        current.status.hasDriver && incoming.status == RideStatus.searching;
    emit(state.copyWith(
      ride: incoming,
      isDriverLocationStale: driverChanged ? false : null,
      notice: driverCancelled
          ? _notice("Your driver cancelled. We're finding you another one.", isError: true)
          : null,
    ));
    if (incoming.status.isTerminal) await _endTracking();
  }

  void _patchLocationFromSnapshot(
    Ride current,
    Ride incoming,
    Emitter<ActiveRideState> emit,
  ) {
    final location = incoming.driverLocation;
    if (incoming.id != current.id ||
        incoming.version != current.version ||
        location == null ||
        location == current.driverLocation ||
        !current.status.hasDriver) {
      return;
    }
    emit(state.copyWith(
      ride: current.withDriverLocation(
        location,
        incoming.driverHeading,
        incoming.driverEtaSeconds,
      ),
    ));
  }

  void _applyLocation(DriverLocationEvent event, Emitter<ActiveRideState> emit) {
    final ride = state.ride!;
    if (!ride.status.hasDriver || event.sequence <= _lastLocationSequence) return;
    _lastLocationSequence = event.sequence;
    _lastLocationAt = _clock();
    emit(state.copyWith(
      ride: ride.withDriverLocation(event.location, event.heading, event.etaSeconds),
      isDriverLocationStale: false,
    ));
  }

  void _onConnectionChanged(_ConnectionChanged event, Emitter<ActiveRideState> emit) {
    final previous = state.connection;
    emit(state.copyWith(connection: event.status));
    final reconnected = event.status == RealtimeConnectionStatus.connected &&
        previous != RealtimeConnectionStatus.connected;
    if (reconnected && state.hasActiveRide) add(const ActiveRideRefreshRequested());
  }

  Future<void> _onRefresh(
    ActiveRideRefreshRequested event,
    Emitter<ActiveRideState> emit,
  ) async {
    final ride = state.ride;
    if (ride == null || ride.status.isTerminal) return;
    try {
      await _apply(await _getRide(ride.id), emit, authoritative: true);
    } on AppException {
      // Connection banners already tell the rider; the next reconnect retries.
    }
  }

  Future<void> _onCancel(
    ActiveRideCancelRequested event,
    Emitter<ActiveRideState> emit,
  ) async {
    final ride = state.ride;
    if (ride == null || state.isCancelling) return;
    if (!ride.status.canBeCancelledByRider) {
      emit(state.copyWith(
        notice: _notice(
          ride.status == RideStatus.completed
              ? "This ride is already completed and can't be cancelled."
              : "Your trip has already started and can't be cancelled.",
          isError: true,
        ),
      ));
      return;
    }

    emit(state.copyWith(isCancelling: true));
    final key = _cancelKey ??= _uuid.v4();
    try {
      await _apply(await _cancelRide(ride.id, idempotencyKey: key), emit, authoritative: true);
    } on ConflictException catch (e) {
      emit(state.copyWith(notice: _notice(e.userMessage, isError: true)));
      add(const ActiveRideRefreshRequested());
    } on AppException catch (e) {
      emit(state.copyWith(notice: _notice(e.userMessage, isError: true)));
    } finally {
      emit(state.copyWith(isCancelling: false));
    }
  }

  void _onSummaryDismissed(
    ActiveRideSummaryDismissed event,
    Emitter<ActiveRideState> emit,
  ) {
    if (state.ride?.status.isTerminal ?? false) {
      emit(ActiveRideState(connection: state.connection));
    }
  }

  Future<void> _onLifecycleChanged(
    ActiveRideAppLifecycleChanged event,
    Emitter<ActiveRideState> emit,
  ) async {
    if (!state.hasActiveRide) return;
    if (event.inForeground) {
      _lastLocationAt = _clock();
      await _tracking.resume();
      add(const ActiveRideRefreshRequested());
    } else {
      await _tracking.pause();
    }
  }

  void _onWatchdog(
    ActiveRideLocationWatchdogTicked event,
    Emitter<ActiveRideState> emit,
  ) {
    final ride = state.ride;
    final expectsMovement = ride != null &&
        (ride.status == RideStatus.driverAssigned ||
            ride.status == RideStatus.driverArriving ||
            ride.status == RideStatus.inProgress);
    if (!expectsMovement) {
      if (state.isDriverLocationStale) {
        emit(state.copyWith(isDriverLocationStale: false));
      }
      return;
    }

    final now = _clock();
    if (now.difference(_lastLocationAt) <= _staleAfter) return;
    if (!state.isDriverLocationStale) {
      emit(state.copyWith(isDriverLocationStale: true));
    }
    final last = _lastStaleRefreshAt;
    if (last == null || now.difference(last) > _staleAfter) {
      _lastStaleRefreshAt = now;
      add(const ActiveRideRefreshRequested());
    }
  }

  Future<void> _endTracking() async {
    _watchdog?.cancel();
    _watchdog = null;
    await _tracking.stop();
    await _store.clear();
  }

  RideNotice _notice(String message, {bool isError = false}) =>
      RideNotice(id: ++_noticeId, message: message, isError: isError);

  @override
  Future<void> close() async {
    _watchdog?.cancel();
    await _eventsSub.cancel();
    await _statusSub.cancel();
    return super.close();
  }
}
