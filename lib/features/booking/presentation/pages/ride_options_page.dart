import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/domain/geo_point.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/mock_map_view.dart';
import '../../../../core/widgets/ride_scaffold.dart';
import '../../../../core/widgets/route_summary.dart';
import '../../../../core/widgets/state_views.dart';
import '../bloc/booking_bloc.dart';
import '../widgets/ride_category_tile.dart';

class RideOptionsPage extends StatefulWidget {
  const RideOptionsPage({super.key});

  @override
  State<RideOptionsPage> createState() => _RideOptionsPageState();
}

class _RideOptionsPageState extends State<RideOptionsPage> {
  @override
  void initState() {
    super.initState();
    final bloc = context.read<BookingBloc>();
    if (bloc.state.estimatesStatus == LoadStatus.initial) {
      bloc.add(const BookingEstimatesRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BookingBloc, BookingState>(
      builder: (context, state) {
        final pickup = state.pickup;
        final dropoff = state.dropoff;
        final selected = state.selectedEstimate;

        return RideScaffold(
          onBack: () => context.pop(),
          map: MockMapView(
            pickup: pickup?.location,
            dropoff: dropoff?.location,
            pickupLabel: pickup?.name,
            dropoffLabel: dropoff?.name,
            route: pickup != null && dropoff != null
                ? routeWaypoints(pickup.location, dropoff.location)
                : const [],
          ),
          panel: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RouteSummary(
                pickup: pickup,
                dropoff: dropoff,
                onPickupTap: () => context.push('${Routes.search}?field=pickup'),
                onDropoffTap: () => context.push('${Routes.search}?field=destination'),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: Text('Choose a ride',
                        style: Theme.of(context).textTheme.titleLarge),
                  ),
                  if (selected != null)
                    Text(
                      '${formatDistance(selected.tripDistanceKm)} · ${formatEta(selected.tripDurationSeconds)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              ..._estimates(context, state),
            ],
          ),
          bottomAction: PrimaryButton(
            label: selected == null ? 'Choose a ride' : 'Choose ${selected.category.label}',
            onPressed: state.canRequest ? () => context.push(Routes.confirm) : null,
          ),
        );
      },
    );
  }

  List<Widget> _estimates(BuildContext context, BookingState state) {
    final bloc = context.read<BookingBloc>();
    switch (state.estimatesStatus) {
      case LoadStatus.initial || LoadStatus.loading:
        return [
          for (var i = 0; i < 3; i++) ...[
            const SkeletonBox(height: 72),
            const SizedBox(height: AppSpacing.sm),
          ],
        ];
      case LoadStatus.failure:
        return [
          ErrorView(
            message: state.estimatesError?.userMessage ?? "Couldn't get prices.",
            onRetry: () => bloc.add(const BookingEstimatesRequested()),
          ),
        ];
      case LoadStatus.success when state.estimates.isEmpty:
        return const [
          EmptyView(
            icon: Icons.no_crash_outlined,
            title: 'No rides available',
            message: 'Try a different pickup or destination.',
          ),
        ];
      case LoadStatus.success:
        return [
          for (final estimate in state.estimates) ...[
            RideCategoryTile(
              estimate: estimate,
              selected: estimate.category == state.selectedCategory,
              onTap: () => bloc.add(BookingCategorySelected(estimate.category)),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ];
    }
  }
}
