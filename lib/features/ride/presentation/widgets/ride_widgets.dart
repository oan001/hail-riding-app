import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/info_banner.dart';
import '../../../../core/widgets/ride_scaffold.dart';
import '../../domain/entities/driver.dart';
import '../../domain/entities/ride_status.dart';
import '../bloc/active_ride_bloc.dart';

class DriverCard extends StatelessWidget {
  const DriverCard({super.key, required this.driver});

  final Driver driver;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
          child: Text(
            driver.initials,
            style: theme.textTheme.titleMedium?.copyWith(color: AppColors.primaryDark),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(driver.name, style: theme.textTheme.titleMedium),
              Row(
                children: [
                  const Icon(Icons.star_rounded, size: 16, color: AppColors.accent),
                  Text(' ${driver.rating.toStringAsFixed(1)} · ${driver.totalTrips} trips',
                      style: theme.textTheme.bodySmall),
                ],
              ),
              Text(driver.vehicle.description, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(
            driver.vehicle.plate,
            style: theme.textTheme.titleMedium?.copyWith(letterSpacing: 1.2),
          ),
        ),
      ],
    );
  }
}

class RideProgress extends StatelessWidget {
  const RideProgress({super.key, required this.status});

  final RideStatus status;

  static const _steps = [
    'Requested',
    'Searching',
    'Driver assigned',
    'Driver arriving',
    'Ride started',
    'Completed',
  ];

  int get _index => switch (status) {
        RideStatus.requested => 0,
        RideStatus.searching => 1,
        RideStatus.driverAssigned => 2,
        RideStatus.driverArriving || RideStatus.driverArrived => 3,
        RideStatus.inProgress => 4,
        RideStatus.completed || RideStatus.cancelled => 5,
      };

  @override
  Widget build(BuildContext context) {
    final label =
        status == RideStatus.driverArrived ? 'Driver arrived' : _steps[_index];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 0; i < _steps.length; i++) ...[
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= _index ? AppColors.primary : AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              if (i < _steps.length - 1) const SizedBox(width: 4),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text('Step ${_index + 1} of ${_steps.length} · $label',
            style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

/// Banner shown over the map when live data is degraded.
Widget? liveStatusBanner(ActiveRideState state) {
  if (state.isDriverLocationStale) {
    return const InfoBanner(
      kind: BannerKind.warning,
      icon: Icons.gps_off_rounded,
      message: "Driver location is delayed. We're trying to reconnect…",
    );
  }
  if (state.isRealtimeDegraded) {
    return const InfoBanner(
      icon: Icons.sync_rounded,
      message: 'Reconnecting to live updates…',
    );
  }
  return null;
}

Future<void> confirmCancelRide(BuildContext context) async {
  final bloc = context.read<ActiveRideBloc>();
  final hasDriver = bloc.state.ride?.driver != null;
  final confirmed = await showConfirmDialog(
    context,
    title: 'Cancel this ride?',
    message: hasDriver
        ? 'Your driver is already on the way.'
        : "We'll stop looking for a driver.",
    confirmLabel: 'Cancel ride',
    destructive: true,
  );
  if (confirmed) bloc.add(const ActiveRideCancelRequested());
}

class PulsingRadar extends StatefulWidget {
  const PulsingRadar({super.key, required this.icon});

  final IconData icon;

  @override
  State<PulsingRadar> createState() => _PulsingRadarState();
}

class _PulsingRadarState extends State<PulsingRadar>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 120,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) => Stack(
          alignment: Alignment.center,
          children: [
            for (var i = 0; i < 3; i++)
              Builder(builder: (_) {
                final t = (_controller.value + i / 3) % 1;
                return Container(
                  width: 40 + 80 * t,
                  height: 40 + 80 * t,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary.withValues(alpha: 0.25 * (1 - t)),
                  ),
                );
              }),
            child!,
          ],
        ),
        child: CircleAvatar(
          radius: 26,
          backgroundColor: AppColors.primary,
          child: Icon(widget.icon, color: Colors.white),
        ),
      ),
    );
  }
}
