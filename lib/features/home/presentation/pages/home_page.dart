import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/domain/place.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/info_banner.dart';
import '../../../../core/widgets/mock_map_view.dart';
import '../../../../core/widgets/ride_scaffold.dart';
import '../../../booking/presentation/bloc/booking_bloc.dart';
import '../../../places/data/place_repository_impl.dart';
import '../cubit/nearby_drivers_cubit.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<NearbyDriversCubit>(),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatefulWidget {
  const _HomeView();

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
  @override
  void initState() {
    super.initState();
    final booking = context.read<BookingBloc>();
    if (booking.state.submitStatus == SubmitStatus.success) {
      booking.add(const BookingReset());
    }
    booking.add(const BookingStarted());
    final pickup = booking.state.pickup;
    if (pickup != null) context.read<NearbyDriversCubit>().watch(pickup.location);
  }

  void _chooseDestination(Place place) {
    context.read<BookingBloc>().add(BookingDropoffChanged(place));
    context.push(Routes.options);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<BookingBloc, BookingState>(
      listenWhen: (p, c) => p.pickup != c.pickup && c.pickup != null,
      listener: (context, state) =>
          context.read<NearbyDriversCubit>().watch(state.pickup!.location),
      child: Builder(builder: (context) {
        final pickup = context.select((BookingBloc b) => b.state.pickup);
        final nearby = context.watch<NearbyDriversCubit>().state;
        return RideScaffold(
          map: MockMapView(
            pickup: pickup?.location,
            pickupLabel: pickup == null ? null : 'You are here',
            nearbyCars: [
              for (final d in nearby.drivers) (location: d.location, heading: d.heading),
            ],
          ),
          panel: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Where to?', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.md),
              _SearchField(
                onTap: () => context.push('${Routes.search}?field=destination&next=options'),
              ),
              const SizedBox(height: AppSpacing.sm),
              _PickupRow(
                pickup: pickup,
                onTap: () => context.push('${Routes.search}?field=pickup'),
              ),
              const SizedBox(height: AppSpacing.md),
              _NearbyStatus(state: nearby),
              const SizedBox(height: AppSpacing.lg),
              Text('Popular destinations',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final place in LocalPlaceRepository.catalog.take(4))
                    ActionChip(
                      avatar: const Icon(Icons.place_outlined, size: 18),
                      label: Text(place.name),
                      onPressed: pickup == null ? null : () => _chooseDestination(place),
                    ),
                ],
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: const Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Icon(Icons.search_rounded),
              SizedBox(width: AppSpacing.md),
              Text('Search destination',
                  style: TextStyle(fontSize: 16, color: AppColors.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickupRow extends StatelessWidget {
  const _PickupRow({required this.pickup, required this.onTap});

  final Place? pickup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.my_location_rounded, color: AppColors.primary),
      title: Text(pickup?.name ?? 'Locating you…'),
      subtitle: Text(pickup?.address ?? 'Pickup'),
      trailing: TextButton(onPressed: onTap, child: const Text('Change')),
    );
  }
}

class _NearbyStatus extends StatelessWidget {
  const _NearbyStatus({required this.state});

  final NearbyDriversState state;

  @override
  Widget build(BuildContext context) {
    return switch (state.status) {
      NearbyDriversStatus.loading => const InfoBanner(
          message: 'Looking for drivers near you…',
          icon: Icons.radar_rounded,
        ),
      NearbyDriversStatus.failure => InfoBanner(
          kind: BannerKind.error,
          message: state.error?.userMessage ?? "Couldn't load nearby drivers.",
          onAction: context.read<NearbyDriversCubit>().retry,
        ),
      NearbyDriversStatus.success when state.drivers.isEmpty => const InfoBanner(
          kind: BannerKind.warning,
          message: 'No drivers nearby right now. You can still request a ride.',
        ),
      NearbyDriversStatus.success => InfoBanner(
          kind: BannerKind.success,
          icon: Icons.local_taxi_rounded,
          message: '${state.drivers.length} drivers nearby · closest '
              '${formatEta(state.closestEtaSeconds!)} away',
        ),
    };
  }
}
