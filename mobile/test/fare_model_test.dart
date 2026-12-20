import 'package:flutter_test/flutter_test.dart';
import 'package:kilo_taxi_mobile/data/models.dart';

void main() {
  test(
    'calculates distance, waiting and extras with the configured minimum',
    () {
      final trip = TripRecord(
        id: 'trip',
        startedAt: DateTime.utc(2026, 12, 20),
        fare: const FareConfig(),
        distanceMeters: 3000,
        activeMs: 600000,
        waitingMs: 120000,
        extras: [
          {'label': '+1 passenger', 'amount': 500},
        ],
      );

      expect(trip.breakdown, {
        'base_mmk': 1500,
        'distance_mmk': 1400,
        'waiting_mmk': 200,
        'extras_mmk': 500,
        'adjustment_mmk': 0,
      });
      expect(trip.total, 3600);
    },
  );

  test('rounds up after applying the minimum', () {
    final trip = TripRecord(
      id: 'trip',
      startedAt: DateTime.utc(2026, 12, 20),
      fare: const FareConfig(baseFare: 1500, minimumFare: 2050, rounding: 100),
    );

    expect(trip.total, 2100);
    expect(trip.breakdown['adjustment_mmk'], 600);
  });

  test('retains the fare authorization and waiting phase after recovery', () {
    final trip = TripRecord(
      id: 'trip',
      startedAt: DateTime.utc(2026, 12, 20),
      fare: const FareConfig(),
      boarded: false,
      fareAuthorization: 'authorization',
    );
    final recovered = TripRecord.fromJson(trip.toJson());
    expect(recovered.boarded, isFalse);
    expect(recovered.fareAuthorization, 'authorization');
  });
}
