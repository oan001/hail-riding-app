import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/geo_point.dart';
import '../../../../core/errors/app_exception.dart';
import '../../domain/nearby_drivers.dart';

enum NearbyDriversStatus { loading, success, failure }

class NearbyDriversState extends Equatable {
  const NearbyDriversState({
    this.status = NearbyDriversStatus.loading,
    this.drivers = const [],
    this.error,
  });

  final NearbyDriversStatus status;
  final List<NearbyDriver> drivers;
  final AppException? error;

  int? get closestEtaSeconds => drivers.isEmpty
      ? null
      : drivers.map((d) => d.etaSeconds).reduce((a, b) => a < b ? a : b);

  @override
  List<Object?> get props => [status, drivers, error];
}

class NearbyDriversCubit extends Cubit<NearbyDriversState> {
  NearbyDriversCubit(
    this._getNearbyDrivers, {
    this.refreshEvery = const Duration(seconds: 15),
  }) : super(const NearbyDriversState());

  final GetNearbyDrivers _getNearbyDrivers;
  final Duration refreshEvery;
  Timer? _timer;
  GeoPoint? _center;

  Future<void> watch(GeoPoint center) async {
    if (center == _center) return;
    _center = center;
    _timer?.cancel();
    _timer = Timer.periodic(refreshEvery, (_) => _load(silent: true));
    await _load();
  }

  Future<void> retry() => _load();

  Future<void> _load({bool silent = false}) async {
    final center = _center;
    if (center == null) return;
    if (!silent) emit(NearbyDriversState(drivers: state.drivers));
    try {
      final drivers = await _getNearbyDrivers(center);
      if (!isClosed) {
        emit(NearbyDriversState(status: NearbyDriversStatus.success, drivers: drivers));
      }
    } on AppException catch (e) {
      if (!isClosed && !silent) {
        emit(NearbyDriversState(status: NearbyDriversStatus.failure, error: e));
      }
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
