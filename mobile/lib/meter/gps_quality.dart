import 'dart:math' as math;

const maximumGpsAccuracyMeters = 30.0;

bool isUsableMapFix({
  required double latitude,
  required double longitude,
  required double accuracy,
  required DateTime timestamp,
  required DateTime now,
}) {
  final age = now.toUtc().difference(timestamp.toUtc());
  return latitude.isFinite &&
      latitude.abs() <= 90 &&
      longitude.isFinite &&
      longitude.abs() <= 180 &&
      accuracy.isFinite &&
      accuracy > 0 &&
      accuracy <= 1000 &&
      age <= const Duration(seconds: 30) &&
      age >= const Duration(seconds: -5);
}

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
