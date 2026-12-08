import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../features/booking/presentation/pages/booking_confirmation_page.dart';
import '../../features/booking/presentation/pages/ride_options_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/places/presentation/pages/place_search_page.dart';
import '../../features/ride/domain/entities/ride.dart';
import '../../features/ride/domain/entities/ride_status.dart';
import '../../features/ride/presentation/bloc/active_ride_bloc.dart';
import '../../features/ride/presentation/pages/driver_assigned_page.dart';
import '../../features/ride/presentation/pages/ride_summary_page.dart';
import '../../features/ride/presentation/pages/searching_page.dart';
import '../../features/ride/presentation/pages/trip_tracking_page.dart';
import '../../features/splash/presentation/cubit/app_start_cubit.dart';
import '../../features/splash/presentation/pages/splash_page.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const home = '/home';
  static const search = '/home/search';
  static const options = '/home/options';
  static const confirm = '/home/confirm';
  static const searching = '/ride/searching';
  static const driver = '/ride/driver';
  static const trip = '/ride/trip';
  static const summary = '/ride/summary';
}

/// Ride screens are derived from ride state, never pushed manually, so the
/// stack always matches the server's view of the ride.
String? rideRouteFor(Ride? ride) => switch (ride?.status) {
      null => null,
      RideStatus.requested || RideStatus.searching => Routes.searching,
      RideStatus.driverAssigned ||
      RideStatus.driverArriving ||
      RideStatus.driverArrived =>
        Routes.driver,
      RideStatus.inProgress => Routes.trip,
      RideStatus.completed || RideStatus.cancelled => Routes.summary,
    };

GoRouter createRouter({
  required AppStartCubit appStart,
  required ActiveRideBloc activeRide,
  required GlobalKey<NavigatorState> navigatorKey,
}) {
  return GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: Routes.splash,
    refreshListenable: _StreamListenable([
      appStart.stream,
      activeRide.stream.map((s) => rideRouteFor(s.ride)).distinct(),
    ]),
    redirect: (context, state) {
      final location = state.matchedLocation;
      if (appStart.state.status != AppStartStatus.ready) {
        return location == Routes.splash ? null : Routes.splash;
      }
      final rideRoute = rideRouteFor(activeRide.state.ride);
      if (rideRoute != null) return location == rideRoute ? null : rideRoute;
      if (location.startsWith('/ride') || location == Routes.splash) {
        return Routes.home;
      }
      return null;
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashPage()),
      GoRoute(
        path: Routes.home,
        builder: (_, _) => const HomePage(),
        routes: [
          GoRoute(
            path: 'search',
            builder: (_, state) => PlaceSearchPage(
              field: PlaceField.fromQuery(state.uri.queryParameters['field']),
              continueToOptions: state.uri.queryParameters['next'] == 'options',
            ),
          ),
          GoRoute(path: 'options', builder: (_, _) => const RideOptionsPage()),
          GoRoute(
            path: 'confirm',
            builder: (_, _) => const BookingConfirmationPage(),
          ),
        ],
      ),
      GoRoute(path: Routes.searching, builder: (_, _) => const SearchingPage()),
      GoRoute(path: Routes.driver, builder: (_, _) => const DriverAssignedPage()),
      GoRoute(path: Routes.trip, builder: (_, _) => const TripTrackingPage()),
      GoRoute(path: Routes.summary, builder: (_, _) => const RideSummaryPage()),
    ],
  );
}

class _StreamListenable extends ChangeNotifier {
  _StreamListenable(List<Stream<Object?>> streams) {
    _subscriptions = [
      for (final s in streams) s.listen((_) => notifyListeners()),
    ];
  }

  late final List<StreamSubscription<Object?>> _subscriptions;

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    super.dispose();
  }
}
