part of 'booking_bloc.dart';

enum LoadStatus { initial, loading, success, failure }

enum SubmitStatus { idle, submitting, success, failure }

class BookingState extends Equatable {
  const BookingState({
    this.pickup,
    this.dropoff,
    this.estimatesStatus = LoadStatus.initial,
    this.estimates = const [],
    this.estimatesError,
    this.selectedCategory,
    this.submitStatus = SubmitStatus.idle,
    this.submitError,
    this.idempotencyKey,
    this.createdRide,
  });

  final Place? pickup;
  final Place? dropoff;
  final LoadStatus estimatesStatus;
  final List<FareEstimate> estimates;
  final AppException? estimatesError;
  final RideCategory? selectedCategory;
  final SubmitStatus submitStatus;
  final AppException? submitError;

  /// One key per booking intent; reused on every retry of that intent.
  final String? idempotencyKey;
  final Ride? createdRide;

  FareEstimate? get selectedEstimate {
    for (final e in estimates) {
      if (e.category == selectedCategory) return e;
    }
    return null;
  }

  bool get isSubmitting => submitStatus == SubmitStatus.submitting;

  bool get canRequest =>
      pickup != null &&
      dropoff != null &&
      (selectedEstimate?.available ?? false) &&
      !isSubmitting;

  BookingState copyWith({
    Place? pickup,
    Place? dropoff,
    LoadStatus? estimatesStatus,
    List<FareEstimate>? estimates,
    AppException? estimatesError,
    RideCategory? selectedCategory,
    SubmitStatus? submitStatus,
    AppException? submitError,
    String? idempotencyKey,
    Ride? createdRide,
    bool clearEstimatesError = false,
    bool clearSubmitError = false,
    bool clearIdempotencyKey = false,
  }) =>
      BookingState(
        pickup: pickup ?? this.pickup,
        dropoff: dropoff ?? this.dropoff,
        estimatesStatus: estimatesStatus ?? this.estimatesStatus,
        estimates: estimates ?? this.estimates,
        estimatesError:
            clearEstimatesError ? null : estimatesError ?? this.estimatesError,
        selectedCategory: selectedCategory ?? this.selectedCategory,
        submitStatus: submitStatus ?? this.submitStatus,
        submitError: clearSubmitError ? null : submitError ?? this.submitError,
        idempotencyKey:
            clearIdempotencyKey ? null : idempotencyKey ?? this.idempotencyKey,
        createdRide: createdRide ?? this.createdRide,
      );

  @override
  List<Object?> get props => [
        pickup,
        dropoff,
        estimatesStatus,
        estimates,
        estimatesError,
        selectedCategory,
        submitStatus,
        submitError,
        idempotencyKey,
        createdRide,
      ];
}
