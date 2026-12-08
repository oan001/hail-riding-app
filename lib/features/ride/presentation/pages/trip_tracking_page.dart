import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/domain/geo_point.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/info_banner.dart';
import '../../../../core/widgets/mock_map_view.dart';
import '../../../../core/widgets/ride_scaffold.dart';
import '../../../../core/widgets/route_summary.dart';
import '../bloc/active_ride_bloc.dart';
import '../widgets/ride_widgets.dart';

class TripTrackingPage extends StatelessWidget {
  const TripTrackingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ActiveRideBloc, ActiveRideState>(
      builder: (context, state) {
        final ride = state.ride;
        if (ride == null) return const Scaffold();
        final theme = Theme.of(context);
        final location = ride.driverLocation ?? ride.pickup.location;
        final eta = ride.driverEtaSeconds;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Your trip is in progress.'),
            ));
          },
          child: RideScaffold(
            mapBanner: liveStatusBanner(state),
            map: MockMapView(
              dropoff: ride.dropoff.location,
              dropoffLabel: ride.dropoff.name,
              driverLocation: location,
              driverHeading: ride.driverHeading,
              driverStale: state.isDriverLocationStale,
              route: routeWaypoints(location, ride.dropoff.location),
            ),
            panel: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  eta == null ? 'On your way' : 'Arriving in ${formatEta(eta)}',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text('Heading to ${ride.dropoff.name}', style: theme.textTheme.bodySmall),
                const SizedBox(height: AppSpacing.lg),
                RideProgress(status: ride.status),
                const SizedBox(height: AppSpacing.lg),
                if (ride.driver != null) DriverCard(driver: ride.driver!),
                const SizedBox(height: AppSpacing.lg),
                RouteSummary(pickup: ride.pickup, dropoff: ride.dropoff),
                const SizedBox(height: AppSpacing.md),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.payments_outlined, color: AppColors.primary),
                  title: Text('${formatMoney(ride.estimatedFare.total)} estimated'),
                  subtitle: const Text('Pay in cash at drop-off'),
                ),
                const InfoBanner(
                  message: 'Rides cannot be cancelled once the trip has started.',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
