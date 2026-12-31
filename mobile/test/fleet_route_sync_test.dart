import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kilo_taxi_mobile/data/models.dart';
import 'package:kilo_taxi_mobile/services/fleet_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('keeps the final offline samples with trip completion', () async {
    final started = DateTime.utc(2026, 12, 31);
    final trip = TripRecord(
      id: 'trip',
      startedAt: started,
      departedAt: started,
      endedAt: started.add(const Duration(hours: 2)),
      fare: const FareConfig(oneDropMmk: 500),
      fareAuthorization: 'test-authorization',
      points: [TripPoint(16.84, 96.15, 8, started)],
      liveSamples: List.generate(2001, (index) => {'sequence': index}),
    );
    final requests = <http.Request>[];
    var status = 'active';
    await http.runWithClient(
      () async {
        await FleetService().submit('http://localhost', 'token', trip);
        status = 'ended';
        await FleetService().submit('http://localhost', 'token', trip);
      },
      () => MockClient((request) async {
        requests.add(request);
        return http.Response(jsonEncode({'status': status}), 200);
      }),
    );

    expect(requests.map((request) => request.url.path), [
      '/driver/active-trips',
      '/driver/active-trips/trip/samples',
      '/driver/active-trips/trip/finish',
      '/driver/active-trips',
      '/driver/active-trips/trip/finish',
    ]);
    expect(jsonDecode(requests[1].body)['samples'], hasLength(2000));
    final finish = jsonDecode(requests[2].body);
    final retry = jsonDecode(requests[4].body);
    expect(finish['samples'], [
      {'sequence': 2000},
    ]);
    expect(retry.containsKey('samples'), isFalse);
    expect(retry['route_points'], finish['route_points']);
    expect(trip.liveSamples, hasLength(2001));
  });
}
