import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../data/models.dart';

class ActiveTripService {
  static const _channel = MethodChannel('kilo_taxi/active_tracking');
  final String base;
  final String token;
  final TripRecord trip;
  Timer? _timer;
  bool _sending = false;
  bool _native = false;
  bool get nativeTracking => _native;

  ActiveTripService(this.base, this.token, this.trip);

  Future<void> _post(String path, Json body) async {
    final response = await http
        .post(
          Uri.parse(
            "${base.replaceFirst(RegExp(r'/+$'), '')}/driver/active-trips$path",
          ),
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Live tracking update failed.');
    }
  }

  Json get startPayload => {
    'client_id': trip.id,
    'departed_at': (trip.departedAt ?? DateTime.now())
        .toUtc()
        .toIso8601String(),
    'fare_authorization': trip.fareAuthorization,
  };

  Future<void> start() async {
    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod<void>('start', {
          ...startPayload,
          'base': base,
          'token': token,
        });
        _native = true;
      } on PlatformException {
        _native = false;
      } on MissingPluginException {
        _native = false;
      }
    }
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => unawaited(sync()),
    );
    unawaited(sync());
  }

  void position(
    double latitude,
    double longitude,
    double accuracy,
    DateTime time,
  ) {
    if (_native) return;
    trip.liveSamples.add({
      'sequence': time.microsecondsSinceEpoch,
      'latitude': latitude,
      'longitude': longitude,
      'accuracy_m': accuracy,
      'recorded_at': time.toUtc().toIso8601String(),
    });
  }

  Future<void> sync() async {
    if (_sending) return;
    _sending = true;
    try {
      await _post('', startPayload);
      final batch = trip.liveSamples.take(2000).toList();
      await _post('/${trip.id}/samples', {
        if (batch.isNotEmpty) 'samples': batch,
        'charge_events': trip.chargeEvents,
        'replace_events': true,
      });
      trip.liveSamples.removeWhere((sample) => batch.contains(sample));
    } catch (_) {
      // Retry on the next tick. Final submission also contains all charge events.
    } finally {
      _sending = false;
    }
  }

  Future<List<Json>> recoverSamples(DateTime after) async {
    final samples = <Json>[];
    if (_native) {
      try {
        final pending = await _channel.invokeListMethod<dynamic>('pending', {
          'client_id': trip.id,
        });
        samples.addAll(
          (pending ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
        );
      } on PlatformException {
        // The server may already have the samples.
      }
    }
    try {
      final uri = Uri.parse(
        "${base.replaceFirst(RegExp(r'/+$'), '')}/driver/active-trips/${trip.id}/samples",
      ).replace(queryParameters: {'after': after.toUtc().toIso8601String()});
      final response = await http
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map;
        samples.addAll(
          (body['samples'] as List).map(
            (e) => Map<String, dynamic>.from(e as Map),
          ),
        );
      }
    } catch (_) {
      // Retry delivery remains available through the native queue.
    }
    final unique = <int, Json>{};
    for (final sample in samples) {
      unique[(sample['sequence'] as num).toInt()] = sample;
    }
    return unique.values.toList()
      ..sort((a, b) => (a['sequence'] as num).compareTo(b['sequence'] as num));
  }

  Future<List<Json>> stop() async {
    _timer?.cancel();
    _timer = null;
    while (_sending) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (!_native) return [];
    try {
      final result = await _channel.invokeListMethod<dynamic>('stop', {
        'client_id': trip.id,
      });
      return (result ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } on PlatformException {
      return [];
    }
  }

  static Future<void> clearNative(String clientId) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('clear', {'client_id': clientId});
    } on MissingPluginException {
      // No native service on this platform.
    } on PlatformException {
      // A later retry can clear the native queue.
    }
  }
}
