import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/domain/geo_point.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/fare_breakdown_view.dart';
import '../../../../core/widgets/mock_map_view.dart';
import '../../../../core/widgets/ride_scaffold.dart';
import '../../../../core/widgets/route_summary.dart';
import '../../domain/entities/ride_status.dart';
import '../bloc/active_ride_bloc.dart';
import '../widgets/ride_widgets.dart';

class SearchingPage extends StatelessWidget {
  const SearchingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ActiveRideBloc, ActiveRideState>(
      builder: (context, state) {
        final ride = state.ride;
        if (ride == null) return const Scaffold();
        final theme = Theme.of(context);

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) confirmCancelRide(context);
          },
          child: RideScaffold(
            mapBanner: liveStatusBanner(state),
            map: MockMapView(
              pickup: ride.pickup.location,
              dropoff: ride.dropoff.location,
              pickupLabel: ride.pickup.name,
              dropoffLabel: ride.dropoff.name,
              route: routeWaypoints(ride.pickup.location, ride.dropoff.location),
            ),
            panel: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: PulsingRadar(icon: ride.category.icon)),
                Text(
                  ride.status == RideStatus.requested
                      ? 'Sending your request…'
                      : 'Finding your driver',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Matching you with a nearby ${ride.category.label} driver · '
                  '${formatMoney(ride.estimatedFare.total)} est.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.lg),
                RideProgress(status: ride.status),
                const SizedBox(height: AppSpacing.lg),
                RouteSummary(pickup: ride.pickup, dropoff: ride.dropoff),
              ],
            ),
            bottomAction: SecondaryButton(
              label: 'Cancel request',
              destructive: true,
              isLoading: state.isCancelling,
              onPressed: () => confirmCancelRide(context),
            ),
          ),
        );
      },
    );
  }
}
