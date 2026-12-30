import 'package:flutter_test/flutter_test.dart';
import 'package:kilo_taxi_mobile/data/models.dart';

void main() {
  TripRecord newTrip({FareConfig fare = const FareConfig()}) =>
      TripRecord(id: 'trip', startedAt: DateTime.utc(2026, 12, 20), fare: fare);

  test('charges every meter from the start', () {
    final trip = newTrip();
    expect(trip.total, 1500);
    trip.distanceMeters = 200;
    expect(trip.total, 1650);
    trip.distanceMeters = 2000;
    expect(trip.total, 2900);
    trip.extras.add({'label': '+1 passenger', 'amount': 500});
    expect(trip.total, 3400);
  });

  test('charges only completed minutes after the waiting allowance', () {
    final trip = newTrip();
    for (final (seconds, expected) in [
      (0, 1500),
      (5, 1500),
      (59, 1500),
      (60, 1500),
      (599, 1500),
      (600, 1500),
      (659, 1500),
      (660, 1700),
      (720, 1900),
    ]) {
      trip.waitingMs = seconds * 1000;
      expect(trip.total, expected, reason: 'Waiting for $seconds seconds');
    }
  });

  test('uses configurable waiting blocks and rounding', () {
    final trip =
        newTrip(
            fare: const FareConfig(
              baseFare: 1200,
              perKm: 800,
              waitingBlockMinutes: 3,
              waitingBlockAmount: 600,
              rounding: 50,
            ),
          )
          ..distanceMeters = 333
          ..waitingMs = 180000;
    expect(trip.breakdown, {
      'base_mmk': 1200,
      'distance_mmk': 266,
      'waiting_mmk': 600,
      'extras_mmk': 0,
      'adjustment_mmk': 34,
    });
    expect(trip.total, 2100);
  });

  test('preserves earlier authorized fare snapshots for recovery', () {
    final fare = FareConfig.fromJson({
      'id': 1,
      'name': 'Default',
      'base_fare': 1500,
      'included_meters': 1000,
      'per_km': 700,
      'per_wait_minute': 100,
      'minimum_fare': 2000,
      'waiting_kph': 5,
      'rounding': 100,
    });
    final trip = newTrip(fare: fare)
      ..distanceMeters = 200
      ..waitingMs = 1000;
    expect(trip.total, 2000);
    expect(fare.snapshot['minimum_fare'], 2000);
    expect(fare.snapshot.containsKey('waiting_block_minutes'), isFalse);
    expect(TripRecord.fromJson(trip.toJson()).total, 2000);
  });

  test('retains authorization and waiting phase after recovery', () {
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
  test('repeated OneDrop charges and event locations survive recovery', () {
    final fare = FareConfig.fromJson({
      'id': 1,
      'name': 'City',
      'base_fare': 1500,
      'per_km': 700,
      'waiting_per_minute': 200,
      'waiting_free_minutes': 10,
      'rounding': 50,
      'one_drop_mmk': 750,
    });
    final trip = newTrip(fare: fare);
    for (var i = 0; i < 3; i++) {
      trip.extras.add({'label': 'OneDrop', 'amount': fare.oneDropMmk});
      trip.chargeEvents.add({
        'event_id': 'event-$i',
        'type': 'one_drop',
        'label': 'OneDrop',
        'amount_mmk': fare.oneDropMmk,
        'latitude': 16.84,
        'longitude': 96.15,
        'fix_status': 'valid',
        'occurred_at': DateTime.utc(2026, 12, 20).toIso8601String(),
      });
    }
    final recovered = TripRecord.fromJson(trip.toJson(includePoints: true));
    expect(recovered.breakdown['extras_mmk'], 2250);
    expect(recovered.fare.oneDropMmk, 750);
    expect(recovered.chargeEvents, hasLength(3));
    expect(recovered.chargeEvents.first['latitude'], 16.84);
  });
}
