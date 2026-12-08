import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/fare_breakdown_view.dart';
import '../../domain/entities/ride.dart';
import '../../domain/entities/ride_status.dart';
import '../bloc/active_ride_bloc.dart';

class RideSummaryPage extends StatelessWidget {
  const RideSummaryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ride = context.select((ActiveRideBloc b) => b.state.ride);
    if (ride == null) return const Scaffold();
    void done() => context.read<ActiveRideBloc>().add(const ActiveRideSummaryDismissed());

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) done();
      },
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                children: [
                  if (ride.status == RideStatus.completed)
                    _CompletedSummary(ride: ride)
                  else
                    _CancelledSummary(ride: ride),
                  const SizedBox(height: AppSpacing.xl),
                  PrimaryButton(
                    label: ride.status == RideStatus.completed ? 'Done' : 'Back to home',
                    onPressed: done,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompletedSummary extends StatefulWidget {
  const _CompletedSummary({required this.ride});

  final Ride ride;

  @override
  State<_CompletedSummary> createState() => _CompletedSummaryState();
}

class _CompletedSummaryState extends State<_CompletedSummary> {
  int _rating = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ride = widget.ride;
    final fare = ride.finalFare ?? ride.estimatedFare;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.check_circle_rounded, size: 64, color: AppColors.primary),
        const SizedBox(height: AppSpacing.md),
        Text("You've arrived", textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
        Text(ride.dropoff.name, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        const SizedBox(height: AppSpacing.lg),
        Text(
          formatMoney(fare.total, currency: fare.currency),
          textAlign: TextAlign.center,
          style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text('Pay in cash to your driver', textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall),
        const SizedBox(height: AppSpacing.xl),
        Row(
          children: [
            _Stat(label: 'Distance', value: formatDistance(ride.tripDistanceKm)),
            _Stat(label: 'Duration', value: formatEta(ride.tripDurationSeconds)),
            _Stat(label: 'Ride', value: ride.category.label),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        FareBreakdownView(fare: fare),
        if (ride.driver != null) ...[
          const SizedBox(height: AppSpacing.xl),
          Text('How was your ride with ${ride.driver!.name.split(' ').first}?',
              textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: '$i star${i == 1 ? '' : 's'}',
                  onPressed: () => setState(() => _rating = i),
                  icon: Icon(
                    i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: AppColors.accent,
                    size: 34,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(value, style: theme.textTheme.titleMedium),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _CancelledSummary extends StatelessWidget {
  const _CancelledSummary({required this.ride});

  final Ride ride;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = switch (ride.cancellationReason) {
      CancellationReason.noDriversAvailable =>
        'No drivers were available nearby. Please try again in a few minutes.',
      CancellationReason.riderCancelled => 'You cancelled this ride.',
      _ => 'This ride was cancelled. You have not been charged.',
    };
    return Column(
      children: [
        const Icon(Icons.cancel_rounded, size: 64, color: AppColors.danger),
        const SizedBox(height: AppSpacing.md),
        Text('Ride cancelled', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        Text(message, textAlign: TextAlign.center),
      ],
    );
  }
}
