import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/domain/place.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../booking/presentation/bloc/booking_bloc.dart';
import '../../data/place_repository_impl.dart';
import '../bloc/place_search_bloc.dart';

enum PlaceField {
  pickup,
  destination;

  static PlaceField fromQuery(String? value) =>
      value == 'pickup' ? PlaceField.pickup : PlaceField.destination;
}

class PlaceSearchPage extends StatelessWidget {
  const PlaceSearchPage({
    super.key,
    required this.field,
    this.continueToOptions = false,
  });

  final PlaceField field;
  final bool continueToOptions;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<PlaceSearchBloc>()..add(const PlaceQueryChanged('')),
      child: _PlaceSearchView(field: field, continueToOptions: continueToOptions),
    );
  }
}

class _PlaceSearchView extends StatelessWidget {
  const _PlaceSearchView({required this.field, required this.continueToOptions});

  final PlaceField field;
  final bool continueToOptions;

  void _select(BuildContext context, Place place) {
    final booking = context.read<BookingBloc>();
    if (field == PlaceField.pickup) {
      booking.add(BookingPickupChanged(place));
      context.pop();
    } else {
      booking.add(BookingDropoffChanged(place));
      continueToOptions ? context.pushReplacement(Routes.options) : context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPickup = field == PlaceField.pickup;
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: Text(isPickup ? 'Set pickup' : 'Where to?')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.md),
            child: TextField(
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: isPickup ? 'Search pickup point' : 'Search destination',
                prefixIcon: const Icon(Icons.search_rounded),
              ),
              onChanged: (q) =>
                  context.read<PlaceSearchBloc>().add(PlaceQueryChanged(q)),
            ),
          ),
          if (isPickup)
            ListTile(
              leading: const Icon(Icons.my_location_rounded, color: AppColors.primary),
              title: const Text('Use current location'),
              subtitle: Text(LocalPlaceRepository.currentLocationPlace.address),
              onTap: () => _select(context, LocalPlaceRepository.currentLocationPlace),
            ),
          Expanded(
            child: BlocBuilder<PlaceSearchBloc, PlaceSearchState>(
              builder: (context, state) {
                if (state.status == PlaceSearchStatus.failure) {
                  return ErrorView(
                    message: state.error!.userMessage,
                    onRetry: () => context
                        .read<PlaceSearchBloc>()
                        .add(PlaceQueryChanged(state.query)),
                  );
                }
                if (state.status == PlaceSearchStatus.loading && state.results.isEmpty) {
                  return const Center(child: LoadingView());
                }
                if (state.results.isEmpty) {
                  return EmptyView(
                    icon: Icons.location_off_outlined,
                    title: 'No places match "${state.query}"',
                    message: 'Try a landmark, area or street name.',
                  );
                }
                return ListView.separated(
                  itemCount: state.results.length,
                  separatorBuilder: (_, _) => const Divider(indent: 72),
                  itemBuilder: (context, i) {
                    final place = state.results[i];
                    return ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.background,
                        child: Icon(Icons.place_outlined, color: AppColors.ink),
                      ),
                      title: Text(place.name),
                      subtitle: Text(place.address),
                      onTap: () => _select(context, place),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
