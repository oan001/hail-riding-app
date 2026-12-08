import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../auth/domain/usecases/ensure_session.dart';
import '../../../ride/domain/usecases/ride_usecases.dart';
import '../../../ride/presentation/bloc/active_ride_bloc.dart';

enum AppStartStatus { loading, ready, failure }

class AppStartState extends Equatable {
  const AppStartState({this.status = AppStartStatus.loading, this.error});

  final AppStartStatus status;
  final AppException? error;

  @override
  List<Object?> get props => [status, error];
}

class AppStartCubit extends Cubit<AppStartState> {
  AppStartCubit({
    required EnsureSession ensureSession,
    required RestoreActiveRide restoreActiveRide,
    required ActiveRideBloc activeRideBloc,
    this.minimumSplash = const Duration(milliseconds: 900),
  })  : _ensureSession = ensureSession,
        _restoreActiveRide = restoreActiveRide,
        _activeRideBloc = activeRideBloc,
        super(const AppStartState());

  final EnsureSession _ensureSession;
  final RestoreActiveRide _restoreActiveRide;
  final ActiveRideBloc _activeRideBloc;
  final Duration minimumSplash;

  Future<void> start() async {
    emit(const AppStartState());
    final splash = Future<void>.delayed(minimumSplash);
    try {
      await _ensureSession();
      final ride = await _restoreActiveRide();
      if (ride != null) {
        _activeRideBloc.add(ActiveRideStarted(ride));
        await _activeRideBloc.stream
            .firstWhere((s) => s.ride?.id == ride.id)
            .timeout(
              const Duration(seconds: 3),
              onTimeout: () => _activeRideBloc.state,
            );
      }
      await splash;
      emit(const AppStartState(status: AppStartStatus.ready));
    } on AppException catch (e) {
      await splash;
      emit(AppStartState(status: AppStartStatus.failure, error: e));
    }
  }
}
