import 'dart:math' as math;

const maximumGpsAccuracyMeters = 30.0;

bool isMovingGpsFix({
  required double? speedKph,
  required double? inferredSpeedKph,
  required double displacementMeters,
  required double accuracyMeters,
}) {
  if (speedKph != null && speedKph >= 3) return true;
  final minimumDisplacement = math.max(8.0, accuracyMeters * 1.5);
  return inferredSpeedKph != null &&
      inferredSpeedKph >= 3 &&
      displacementMeters >= minimumDisplacement;
}

double gpsDistanceThreshold(double accuracyMeters) =>
    math.max(3.0, math.min(12.0, accuracyMeters * .5));
