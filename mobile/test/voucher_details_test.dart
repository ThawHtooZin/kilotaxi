import 'package:flutter_test/flutter_test.dart';
import 'package:kilo_taxi_mobile/data/models.dart';

void main() {
  test('voucher details survive serialization and fleet history', () {
    final trip = TripRecord(
      id: 'trip',
      startedAt: DateTime.utc(2026, 12, 20, 1),
      endedAt: DateTime.utc(2026, 12, 20, 2),
      fare: const FareConfig(),
      maxSpeedKph: 53.4,
      startLocality: 'Yangon, Myanmar',
      endLocality: 'Yangon, Myanmar',
    );
    final restored = TripRecord.fromJson(trip.toJson(includePoints: true));
    expect(restored.maxSpeedKph, 53.4);
    expect(restored.startLocality, 'Yangon, Myanmar');
    final payload = trip.submission();
    final history = TripRecord.fromFleet(
      {...payload, 'fare_snapshot': trip.fare.snapshot},
      1,
      'https://example.com',
    );
    expect(history.maxSpeedKph, 53.4);
    expect(history.endLocality, 'Yangon, Myanmar');
  });
}
