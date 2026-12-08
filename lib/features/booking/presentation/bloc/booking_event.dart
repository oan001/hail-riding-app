part of 'booking_bloc.dart';

sealed class BookingEvent extends Equatable {
  const BookingEvent();

  @override
  List<Object?> get props => [];
}

final class BookingStarted extends BookingEvent {
  const BookingStarted();
}

final class BookingPickupChanged extends BookingEvent {
  const BookingPickupChanged(this.place);

  final Place place;

  @override
  List<Object?> get props => [place];
}

final class BookingDropoffChanged extends BookingEvent {
  const BookingDropoffChanged(this.place);

  final Place place;

  @override
  List<Object?> get props => [place];
}

final class BookingEstimatesRequested extends BookingEvent {
  const BookingEstimatesRequested();
}

final class BookingCategorySelected extends BookingEvent {
  const BookingCategorySelected(this.category);

  final RideCategory category;

  @override
  List<Object?> get props => [category];
}

final class BookingRideRequested extends BookingEvent {
  const BookingRideRequested();
}

final class BookingReset extends BookingEvent {
  const BookingReset();
}

final class BookingErrorDismissed extends BookingEvent {
  const BookingErrorDismissed();
}
