import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/domain/geo_point.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/fare_breakdown_view.dart';
import '../../../../core/widgets/info_banner.dart';
import '../../../../core/widgets/mock_map_view.dart';
import '../../../../core/widgets/ride_scaffold.dart';
import '../../../../core/widgets/route_summary.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../ride/presentation/bloc/active_ride_bloc.dart';
import '../bloc/booking_bloc.dart';

class BookingConfirmationPage extends StatelessWidget {
  const BookingConfirmationPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<BookingBloc, BookingState>(
      listenWhen: (p, c) => p.submitStatus != c.submitStatus,
      listener: (context, state) {
        if (state.submitStatus == SubmitStatus.success && state.createdRide != null) {
          context.read<ActiveRideBloc>().add(ActiveRideStarted(state.createdRide!));
        }
      },
      builder: (context, state) {
        final estimate = state.selectedEstimate;
        final pickup = state.pickup;
        final dropoff = state.dropoff;

        if (state.submitStatus == SubmitStatus.success) {
          return const Scaffold(body: Center(child: LoadingView(message: 'Ride booked')));
        }
        if (estimate == null || pickup == null || dropoff == null) {
          return Scaffold(
            appBar: AppBar(),
            body: EmptyView(
              title: 'Nothing to confirm',
              message: 'Choose a destination and ride type first.',
              actionLabel: 'Go back',
              onAction: () => context.pop(),
            ),
          );
        }

        final theme = Theme.of(context);
        final category = estimate.category;
        return PopScope(
          canPop: !state.isSubmitting,
          child: RideScaffold(
            onBack: state.isSubmitting ? null : () => context.pop(),
            map: MockMapView(
              pickup: pickup.location,
              dropoff: dropoff.location,
              pickupLabel: pickup.name,
              dropoffLabel: dropoff.name,
              route: routeWaypoints(pickup.location, dropoff.location),
            ),
            panel: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Confirm your ride', style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                RouteSummary(pickup: pickup, dropoff: dropoff),
                const SizedBox(height: AppSpacing.md),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: AppColors.background,
                    child: Icon(category.icon, color: AppColors.ink),
                  ),
                  title: Text('${category.label} · ${category.seats} seats'),
                  subtitle: Text(
                    'Pickup in ~${formatEta(estimate.pickupEtaSeconds)} · '
                    'trip ${formatEta(estimate.tripDurationSeconds)}',
                  ),
                ),
                FareBreakdownView(fare: estimate.fare, totalLabel: 'Estimated total'),
                const SizedBox(height: AppSpacing.md),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.payments_outlined, color: AppColors.primary),
                  title: Text('Cash'),
                  subtitle: Text('Final fare depends on actual distance and time.'),
                ),
                if (state.submitError != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  InfoBanner(
                    kind: BannerKind.error,
                    message: _submitErrorMessage(state.submitError!),
                  ),
                ],
              ],
            ),
            bottomAction: PrimaryButton(
              label: state.submitError == null
                  ? 'Request ${category.label}'
                  : 'Try again',
              isLoading: state.isSubmitting,
              onPressed: state.canRequest
                  ? () => context.read<BookingBloc>().add(const BookingRideRequested())
                  : null,
            ),
          ),
        );
      },
    );
  }

  String _submitErrorMessage(AppException error) => error.isRetryable
      ? "${error.userMessage} It's safe to retry: you won't be booked twice."
      : error.userMessage;
}
