import 'package:flutter_test/flutter_test.dart';
import 'package:kilo_taxi_mobile/meter/gps_quality.dart';

void main() {
  test(
    'map accepts fresh stationary fixes and rejects stale or invalid fixes',
    () {
      final now = DateTime.utc(2026, 12, 23, 8);
      bool usable({
        double latitude = 16.84,
        double longitude = 96.15,
        double accuracy = 8,
        Duration age = Duration.zero,
      }) => isUsableMapFix(
        latitude: latitude,
        longitude: longitude,
        accuracy: accuracy,
        timestamp: now.subtract(age),
        now: now,
      );

      expect(usable(), isTrue);
      expect(usable(accuracy: 150), isTrue);
      expect(usable(age: const Duration(seconds: 31)), isFalse);
      expect(usable(age: const Duration(seconds: -6)), isFalse);
      expect(usable(latitude: 91), isFalse);
      expect(usable(longitude: double.nan), isFalse);
      expect(usable(accuracy: 1001), isFalse);
    },
  );

  test('stationary GPS drift does not add route distance', () {
    expect(
      isMovingGpsFix(
        speedKph: 0,
        inferredSpeedKph: 12,
        displacementMeters: 4,
        accuracyMeters: 12,
      ),
      isFalse,
    );
    expect(
      isMovingGpsFix(
        speedKph: null,
        inferredSpeedKph: 12,
        displacementMeters: 4,
        accuracyMeters: 12,
      ),
      isFalse,
    );
  });

  test('moving fixes and reliable inferred movement are accepted', () {
    expect(
      isMovingGpsFix(
        speedKph: 35,
        inferredSpeedKph: null,
        displacementMeters: 0,
        accuracyMeters: 8,
      ),
      isTrue,
    );
    expect(
      isMovingGpsFix(
        speedKph: 0,
        inferredSpeedKph: 18,
        displacementMeters: 25,
        accuracyMeters: 8,
      ),
      isTrue,
    );
    expect(
      isMovingGpsFix(
        speedKph: null,
        inferredSpeedKph: 18,
        displacementMeters: 25,
        accuracyMeters: 8,
      ),
      isTrue,
    );
    expect(gpsDistanceThreshold(20), 10);
  });
}
