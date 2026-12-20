import 'package:flutter_test/flutter_test.dart';
import 'package:kilo_taxi_mobile/meter/gps_quality.dart';

void main() {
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
