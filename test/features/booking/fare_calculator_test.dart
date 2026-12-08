import 'package:flutter_test/flutter_test.dart';
import 'package:hail_riding/core/domain/geo_point.dart';
import 'package:hail_riding/core/domain/ride_category.dart';
import 'package:hail_riding/features/booking/domain/services/fare_calculator.dart';
import 'package:hail_riding/features/booking/domain/services/route_estimator.dart';

void main() {
  const calculator = FareCalculator();

  group('FareCalculator', () {
    test('adds base, distance, time and booking fee', () {
      final fare = calculator.calculate(
        category: RideCategory.economy,
        distanceKm: 10,
        durationSeconds: 20 * 60,
      );

      // 100 + 10*35 + 20*5 = 550, + 20 booking fee
      expect(fare.baseFare, 100);
      expect(fare.distanceFare, 350);
      expect(fare.timeFare, 100);
      expect(fare.total, 570);
      expect(fare.minimumFareApplied, isFalse);
      expect(fare.currency, 'PKR');
    });

    test('applies the minimum fare to short trips', () {
      final fare = calculator.calculate(
        category: RideCategory.economy,
        distanceKm: 1,
        durationSeconds: 120,
      );

      // metered 145 < minimum 200, + 20 booking fee
      expect(fare.minimumFareApplied, isTrue);
      expect(fare.total, 220);
    });

    test('applies surge to the metered fare but not the booking fee', () {
      final fare = calculator.calculate(
        category: RideCategory.economy,
        distanceKm: 10,
        durationSeconds: 20 * 60,
        surgeMultiplier: 1.5,
      );

      // 550 * 1.5 = 825, + 20 = 845, rounded to nearest 10
      expect(fare.total, 850);
      expect(fare.hasSurge, isTrue);
    });

    test('clamps surge between 1x and the maximum', () {
      final low = calculator.calculate(
        category: RideCategory.economy,
        distanceKm: 10,
        durationSeconds: 1200,
        surgeMultiplier: 0.5,
      );
      final high = calculator.calculate(
        category: RideCategory.economy,
        distanceKm: 10,
        durationSeconds: 1200,
        surgeMultiplier: 10,
      );

      expect(low.surgeMultiplier, 1.0);
      expect(high.surgeMultiplier, 3.0);
    });

    test('prices premium categories higher for the same trip', () {
      double total(RideCategory c) => calculator
          .calculate(category: c, distanceKm: 8, durationSeconds: 900)
          .total;

      expect(total(RideCategory.bike), lessThan(total(RideCategory.economy)));
      expect(total(RideCategory.economy), lessThan(total(RideCategory.comfort)));
      expect(total(RideCategory.comfort), lessThan(total(RideCategory.xl)));
      expect(total(RideCategory.xl), lessThan(total(RideCategory.business)));
    });

    test('rejects negative distance or duration', () {
      expect(
        () => calculator.calculate(
          category: RideCategory.economy,
          distanceKm: -1,
          durationSeconds: 60,
        ),
        throwsArgumentError,
      );
    });
  });

  group('RouteEstimator', () {
    test('scales straight-line distance and derives duration', () {
      const estimator = RouteEstimator(roadFactor: 1.0, averageSpeedKmh: 30);
      const a = GeoPoint(24.8475, 67.0329);
      final b = GeoPoint(24.8475 + 0.09, 67.0329); // ~10 km north

      final route = estimator.estimate(a, b);

      expect(route.distanceKm, closeTo(10, 0.1));
      expect(route.durationSeconds, closeTo(1200, 15));
    });

    test('never returns less than one minute', () {
      const a = GeoPoint(24.8475, 67.0329);
      expect(const RouteEstimator().estimate(a, a).durationSeconds, 60);
    });
  });
}
