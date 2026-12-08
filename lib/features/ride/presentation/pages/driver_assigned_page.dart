import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/domain/geo_point.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/mock_map_view.dart';
import '../../../../core/widgets/ride_scaffold.dart';
import '../../../../core/widgets/route_summary.dart';
import '../../domain/entities/ride.dart';
import '../../domain/entities/ride_status.dart';
import '../bloc/active_ride_bloc.dart';
import '../widgets/ride_widgets.dart';

class DriverAssignedPage extends StatelessWidget {
  const DriverAssignedPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ActiveRideBloc, ActiveRideState>(
      builder: (context, state) {
        final ride = state.ride;
        final driver = ride?.driver;
        if (ride == null || driver == null) return const Scaffold();
        final theme = Theme.of(context);
        final driverLocation = ride.driverLocation;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) confirmCancelRide(context);
          },
          child: RideScaffold(
            mapBanner: liveStatusBanner(state),
            map: MockMapView(
              pickup: ride.pickup.location,
              pickupLabel: 'Pickup',
              driverLocation: driverLocation,
              driverHeading: ride.driverHeading,
              driverStale: state.isDriverLocationStale,
              route: driverLocation == null
                  ? const []
                  : routeWaypoints(driverLocation, ride.pickup.location),
            ),
            panel: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_headline(ride), style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  ride.status == RideStatus.driverArrived
                      ? 'Meet ${driver.name.split(' ').first} at ${ride.pickup.name}'
                      : 'On the way to your pickup point',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.lg),
                RideProgress(status: ride.status),
                const SizedBox(height: AppSpacing.lg),
                DriverCard(driver: driver),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Call',
                        icon: Icons.call_outlined,
                        onPressed: () => _notAvailable(context),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: SecondaryButton(
                        label: 'Message',
                        icon: Icons.chat_bubble_outline_rounded,
                        onPressed: () => _notAvailable(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                RouteSummary(pickup: ride.pickup, dropoff: ride.dropoff),
              ],
            ),
            bottomAction: SecondaryButton(
              label: 'Cancel ride',
              destructive: true,
              isLoading: state.isCancelling,
              onPressed: () => confirmCancelRide(context),
            ),
          ),
        );
      },
    );
  }

  String _headline(Ride ride) {
    final eta = ride.driverEtaSeconds;
    return switch (ride.status) {
      RideStatus.driverArrived => 'Your driver has arrived',
      _ when eta != null => 'Arriving in ${formatEta(eta)}',
      _ => 'Driver assigned',
    };
  }

  void _notAvailable(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Calls and chat are not part of this prototype.')),
    );
  }
}
