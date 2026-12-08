import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import '../domain/fare_breakdown.dart';
import '../domain/ride_category.dart';
import '../utils/formatters.dart';

class FareBreakdownView extends StatelessWidget {
  const FareBreakdownView({super.key, required this.fare, this.totalLabel = 'Total'});

  final FareBreakdown fare;
  final String totalLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String money(double v) => formatMoney(v, currency: fare.currency);

    return Column(
      children: [
        _row(context, 'Base fare', money(fare.baseFare)),
        _row(context, 'Distance', money(fare.distanceFare)),
        _row(context, 'Time', money(fare.timeFare)),
        if (fare.hasSurge)
          _row(context, 'Busy-time multiplier', '×${fare.surgeMultiplier.toStringAsFixed(1)}'),
        if (fare.minimumFareApplied)
          _row(context, 'Minimum fare applied', '✓'),
        _row(context, 'Booking fee', money(fare.bookingFee)),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Divider(),
        ),
        Row(
          children: [
            Expanded(child: Text(totalLabel, style: theme.textTheme.titleMedium)),
            Text(money(fare.total), style: theme.textTheme.titleLarge),
          ],
        ),
      ],
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    final style = Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style?.copyWith(color: AppColors.muted))),
          Text(value, style: style),
        ],
      ),
    );
  }
}

extension RideCategoryVisuals on RideCategory {
  IconData get icon => switch (this) {
        RideCategory.bike => Icons.two_wheeler_rounded,
        RideCategory.economy => Icons.directions_car_filled_rounded,
        RideCategory.comfort => Icons.airline_seat_recline_extra_rounded,
        RideCategory.xl => Icons.airport_shuttle_rounded,
        RideCategory.business => Icons.workspace_premium_rounded,
      };
}
