import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hail_riding/app/theme/app_theme.dart';
import 'package:hail_riding/core/domain/ride_category.dart';
import 'package:hail_riding/core/errors/app_exception.dart';
import 'package:hail_riding/core/utils/formatters.dart';
import 'package:hail_riding/core/widgets/app_buttons.dart';
import 'package:hail_riding/features/booking/domain/usecases/booking_usecases.dart';
import 'package:hail_riding/features/booking/presentation/bloc/booking_bloc.dart';
import 'package:hail_riding/features/booking/presentation/pages/booking_confirmation_page.dart';
import 'package:hail_riding/features/booking/presentation/pages/ride_options_page.dart';
import 'package:hail_riding/features/places/domain/place_repository.dart';
import 'package:hail_riding/features/ride/domain/entities/ride.dart';
import 'package:hail_riding/features/ride/domain/entities/ride_status.dart';
import 'package:hail_riding/features/ride/domain/usecases/ride_usecases.dart';
import 'package:hail_riding/features/ride/presentation/bloc/active_ride_bloc.dart';
import 'package:hail_riding/features/ride/presentation/pages/ride_summary_page.dart';

import '../helpers/fakes.dart';

void main() {
  late FakeBookingRepository bookingRepo;
  late FakeRideRepository rideRepo;
  late FakeConnectivity connectivity;
  late BookingBloc booking;
  late ActiveRideBloc activeRide;

  setUp(() {
    bookingRepo = FakeBookingRepository();
    rideRepo = FakeRideRepository();
    connectivity = FakeConnectivity();
    booking = BookingBloc(
      estimateFares: EstimateFares(bookingRepo),
      requestRide: RequestRide(rideRepo),
      getCurrentLocation: GetCurrentLocation(FakePlaceRepository()),
      connectivity: connectivity,
    );
    activeRide = ActiveRideBloc(
      tracking: FakeTrackingRepository(),
      getRide: GetRide(rideRepo),
      cancelRide: CancelRide(rideRepo),
      store: FakeActiveRideStore(),
      watchdogInterval: const Duration(hours: 1),
    );
  });

  tearDown(() async {
    await booking.close();
    await activeRide.close();
  });

  Future<void> pumpPage(WidgetTester tester, Widget page) async {
    tester.view
      ..physicalSize = const Size(430, 932)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: booking),
          BlocProvider.value(value: activeRide),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: page),
      ),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(pumpEventQueue);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> chooseRoute(WidgetTester tester) async {
    booking
      ..add(const BookingPickupChanged(pickupPlace))
      ..add(const BookingDropoffChanged(dropoffPlace));
    await tester.runAsync(pumpEventQueue);
  }

  group('RideOptionsPage', () {
    testWidgets('lists every category with its price and lets the rider pick one',
        (tester) async {
      await chooseRoute(tester);
      await pumpPage(tester, const RideOptionsPage());
      await settle(tester);

      final estimates = buildEstimates();
      for (final e in estimates) {
        expect(find.text(e.category.label), findsWidgets);
        expect(find.text(formatMoney(e.fare.total)), findsOneWidget);
      }
      expect(find.text('Choose Go'), findsOneWidget);

      await tester.tap(find.text(RideCategory.comfort.label));
      await settle(tester);

      expect(booking.state.selectedCategory, RideCategory.comfort);
      expect(find.text('Choose Comfort'), findsOneWidget);
    });

    testWidgets('shows an error with a working retry', (tester) async {
      bookingRepo.onEstimate = () async => throw const RequestTimeoutException();
      await chooseRoute(tester);
      await pumpPage(tester, const RideOptionsPage());
      await settle(tester);

      expect(find.text(const RequestTimeoutException().userMessage), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);

      bookingRepo.onEstimate = null;
      await tester.tap(find.text('Try again'));
      await settle(tester);

      expect(find.text('Try again'), findsNothing);
      expect(find.text('Choose Go'), findsOneWidget);
    });
  });

  group('BookingConfirmationPage', () {
    testWidgets('tapping request repeatedly books exactly one ride', (tester) async {
      final pending = Completer<Ride>();
      rideRepo.onRequest = (_) => pending.future;
      await chooseRoute(tester);
      await pumpPage(tester, const BookingConfirmationPage());
      await settle(tester);

      final request = find.text('Request Go');
      expect(request, findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byType(PrimaryButton), warnIfMissed: false);
      }
      await tester.runAsync(pumpEventQueue);
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsWidgets);

      pending.complete(buildRide(status: RideStatus.requested));
      await settle(tester);

      expect(rideRepo.requestKeys, hasLength(1));
      expect(find.text('Ride booked'), findsOneWidget);
      expect(activeRide.state.ride?.id, 'ride_1');
    });

    testWidgets('offline request explains that retrying is safe', (tester) async {
      connectivity.online = false;
      await chooseRoute(tester);
      await pumpPage(tester, const BookingConfirmationPage());
      await settle(tester);

      await tester.tap(find.text('Request Go'));
      await settle(tester);

      expect(find.textContaining("You're offline"), findsOneWidget);
      expect(find.textContaining("won't be booked twice"), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(rideRepo.requestKeys, isEmpty);
    });
  });

  group('RideSummaryPage', () {
    testWidgets('shows the final fare and returns home on Done', (tester) async {
      final finalFare = testFare;
      activeRide.add(ActiveRideStarted(buildRide(
        status: RideStatus.completed,
        driver: testDriver,
        finalFare: finalFare,
      )));
      await tester.runAsync(pumpEventQueue);
      await pumpPage(tester, const RideSummaryPage());
      await settle(tester);

      expect(find.text("You've arrived"), findsOneWidget);
      expect(find.text(formatMoney(finalFare.total)), findsWidgets);

      await tester.tap(find.text('Done'));
      await tester.runAsync(pumpEventQueue);

      expect(activeRide.state.ride, isNull);
    });
  });
}
