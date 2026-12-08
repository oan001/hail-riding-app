import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/connectivity/connectivity_service.dart';
import '../../../../core/domain/place.dart';
import '../../../../core/domain/ride_category.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../places/domain/place_repository.dart';
import '../../../ride/domain/entities/ride.dart';
import '../../domain/entities/fare_estimate.dart';
import '../../domain/usecases/booking_usecases.dart';

part 'booking_event.dart';
part 'booking_state.dart';

class BookingBloc extends Bloc<BookingEvent, BookingState> {
  BookingBloc({
    required EstimateFares estimateFares,
    required RequestRide requestRide,
    required GetCurrentLocation getCurrentLocation,
    required ConnectivityService connectivity,
    Uuid uuid = const Uuid(),
  })  : _estimateFares = estimateFares,
        _requestRide = requestRide,
        _getCurrentLocation = getCurrentLocation,
        _connectivity = connectivity,
        _uuid = uuid,
        super(const BookingState()) {
    on<BookingStarted>(_onStarted, transformer: droppable());
    on<BookingPickupChanged>(_onPickupChanged);
    on<BookingDropoffChanged>(_onDropoffChanged);
    on<BookingEstimatesRequested>(_onEstimatesRequested, transformer: restartable());
    on<BookingCategorySelected>(_onCategorySelected);
    on<BookingRideRequested>(_onRideRequested, transformer: droppable());
    on<BookingReset>((_, emit) => emit(BookingState(pickup: state.pickup)));
    on<BookingErrorDismissed>(
      (_, emit) => emit(state.copyWith(clearSubmitError: true, submitStatus: SubmitStatus.idle)),
    );
  }

  final EstimateFares _estimateFares;
  final RequestRide _requestRide;
  final GetCurrentLocation _getCurrentLocation;
  final ConnectivityService _connectivity;
  final Uuid _uuid;

  Future<void> _onStarted(BookingStarted event, Emitter<BookingState> emit) async {
    if (state.pickup != null) return;
    final place = await _getCurrentLocation();
    if (state.pickup == null) emit(state.copyWith(pickup: place));
  }

  void _onPickupChanged(BookingPickupChanged event, Emitter<BookingState> emit) {
    if (event.place == state.pickup) return;
    emit(state.copyWith(pickup: event.place, clearIdempotencyKey: true));
    if (state.dropoff != null) add(const BookingEstimatesRequested());
  }

  void _onDropoffChanged(BookingDropoffChanged event, Emitter<BookingState> emit) {
    if (event.place == state.dropoff) return;
    emit(state.copyWith(dropoff: event.place, clearIdempotencyKey: true));
    if (state.pickup != null) add(const BookingEstimatesRequested());
  }

  Future<void> _onEstimatesRequested(
    BookingEstimatesRequested event,
    Emitter<BookingState> emit,
  ) async {
    final pickup = state.pickup;
    final dropoff = state.dropoff;
    if (pickup == null || dropoff == null) return;

    emit(state.copyWith(estimatesStatus: LoadStatus.loading, clearEstimatesError: true));
    try {
      final estimates = await _estimateFares(pickup: pickup, dropoff: dropoff);
      final available = estimates.where((e) => e.available).map((e) => e.category);
      final keep = available.contains(state.selectedCategory);
      emit(state.copyWith(
        estimatesStatus: LoadStatus.success,
        estimates: estimates,
        selectedCategory: keep
            ? state.selectedCategory
            : (available.contains(RideCategory.economy)
                ? RideCategory.economy
                : available.firstOrNull),
      ));
    } on AppException catch (e) {
      emit(state.copyWith(estimatesStatus: LoadStatus.failure, estimatesError: e));
    }
  }

  void _onCategorySelected(BookingCategorySelected event, Emitter<BookingState> emit) {
    if (state.isSubmitting || event.category == state.selectedCategory) return;
    emit(state.copyWith(selectedCategory: event.category, clearIdempotencyKey: true));
  }

  Future<void> _onRideRequested(
    BookingRideRequested event,
    Emitter<BookingState> emit,
  ) async {
    if (!state.canRequest) return;
    final key = state.idempotencyKey ?? _uuid.v4();
    emit(state.copyWith(
      submitStatus: SubmitStatus.submitting,
      idempotencyKey: key,
      clearSubmitError: true,
    ));

    if (!await _connectivity.isOnline()) {
      emit(state.copyWith(
        submitStatus: SubmitStatus.failure,
        submitError: const NetworkException(),
      ));
      return;
    }

    try {
      final ride = await _requestRide(
        pickup: state.pickup!,
        dropoff: state.dropoff!,
        category: state.selectedCategory!,
        idempotencyKey: key,
      );
      emit(state.copyWith(submitStatus: SubmitStatus.success, createdRide: ride));
    } on AppException catch (e) {
      emit(state.copyWith(submitStatus: SubmitStatus.failure, submitError: e));
    }
  }
}
