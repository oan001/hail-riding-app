import 'package:equatable/equatable.dart';

class FareBreakdown extends Equatable {
  const FareBreakdown({
    required this.baseFare,
    required this.distanceFare,
    required this.timeFare,
    required this.bookingFee,
    required this.surgeMultiplier,
    required this.minimumFareApplied,
    required this.total,
    this.currency = 'PKR',
  });

  final double baseFare;
  final double distanceFare;
  final double timeFare;
  final double bookingFee;
  final double surgeMultiplier;
  final bool minimumFareApplied;
  final double total;
  final String currency;

  bool get hasSurge => surgeMultiplier > 1.0;

  @override
  List<Object?> get props => [
        baseFare,
        distanceFare,
        timeFare,
        bookingFee,
        surgeMultiplier,
        minimumFareApplied,
        total,
        currency,
      ];
}
