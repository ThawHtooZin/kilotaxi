import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../data/models.dart';
import 'active_trip_service.dart';

class FleetRequestException implements Exception {
  final int statusCode;
  final String message;
  const FleetRequestException(this.statusCode, this.message);
  @override
  String toString() => message;
}

class FleetService {
  final FlutterSecureStorage secureStorage = const FlutterSecureStorage();

  Future<String?> get token => secureStorage.read(key: 'fleet_token');

  Future<void> saveToken(String value) =>
      secureStorage.write(key: 'fleet_token', value: value);

  Future<void> clearToken() => secureStorage.delete(key: 'fleet_token');

  String normalizeBase(String base) {
    final normalized = base.trim().replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(normalized);
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const FormatException('Enter a valid API address.');
    }
    return normalized;
  }

  Uri _uri(String base, String endpoint) =>
      Uri.parse(normalizeBase(base) + endpoint);

  Future<Json> _decode(http.Response response) async {
    final data = jsonDecode(response.body);
    if (data is! Map) throw const FormatException('Unexpected fleet response.');
    final result = Map<String, dynamic>.from(data);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FleetRequestException(
        response.statusCode,
        result['message'] as String? ?? 'Fleet request failed.',
      );
    }
    return result;
  }

  Future<Json> _withFareModel(
    Future<http.Response> Function(String model) request,
  ) async {
    const model = 'operations-v5';
    final response = await request(model);
    final result = await _decode(response);
    return {...result, '_fare_model': model};
  }

  Future<Json> config(String base, String credential) async {
    return _withFareModel(
      (model) => http
          .get(
            _uri(base, '/driver/config'),
            headers: {
              'Accept': 'application/json',
              'X-Fare-Model': model,
              'Authorization': 'Bearer $credential',
            },
          )
          .timeout(const Duration(seconds: 5)),
    );
  }

  Future<Json> login(String base, String phone, String password) async {
    return _withFareModel(
      (model) => http
          .post(
            _uri(base, '/driver/login'),
            headers: {
              'Accept': 'application/json',
              'X-Fare-Model': model,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'phone': phone, 'password': password}),
          )
          .timeout(const Duration(seconds: 12)),
    );
  }

  Future<void> register(
    String base, {
    required String name,
    required String phone,
    required String password,
    required String confirmation,
    required List<int> photo,
    required String photoName,
    required String address,
    required String carType,
    required String vehicleModel,
    required String registration,
  }) async {
    final request =
        http.MultipartRequest('POST', _uri(base, '/driver/register'))
          ..headers['Accept'] = 'application/json'
          ..fields.addAll({
            'name': name,
            'phone': phone,
            'password': password,
            'password_confirmation': confirmation,
            'address': address,
            'car_type': carType,
            'vehicle_model': vehicleModel,
            'registration': registration,
          })
          ..files.add(
            http.MultipartFile.fromBytes(
              'profile_photo',
              photo,
              filename: photoName,
            ),
          );
    final streamed = await request.send().timeout(const Duration(seconds: 30));
    final response = await http.Response.fromStream(streamed);
    await _decode(response);
  }

  Future<Uint8List?> driverPhoto(String base, String credential) async {
    final response = await http
        .get(
          _uri(base, '/driver/photo'),
          headers: {'Authorization': 'Bearer $credential', 'Accept': 'image/*'},
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw const FleetRequestException(0, 'Could not load driver photo.');
    }
    return response.bodyBytes;
  }

  Future<void> logout(String base, String credential) async {
    final response = await http
        .post(
          _uri(base, '/driver/logout'),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $credential',
          },
        )
        .timeout(const Duration(seconds: 8));
    await _decode(response);
  }

  Future<String?> contact(String base) async {
    final response = await http
        .get(_uri(base, '/contact'), headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 8));
    return (await _decode(response))['hotline'] as String?;
  }

  Future<void> submit(String base, String credential, TripRecord trip) async {
    final submission = trip.submission();
    if (trip.fare.oneDropMmk != null && trip.departedAt != null) {
      final tracking = ActiveTripService(base, credential, trip);
      final start = await http
          .post(
            _uri(base, '/driver/active-trips'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $credential',
            },
            body: jsonEncode(tracking.startPayload),
          )
          .timeout(const Duration(seconds: 15));
      final state = await _decode(start);
      if (state['status'] == 'active') {
        const batchSize = 2000;
        var offset = 0;
        while (trip.liveSamples.length - offset > batchSize) {
          final end = offset + batchSize;
          final batch = await http
              .post(
                _uri(base, '/driver/active-trips/${trip.id}/samples'),
                headers: {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer $credential',
                },
                body: jsonEncode({
                  'samples': trip.liveSamples.sublist(offset, end),
                }),
              )
              .timeout(const Duration(seconds: 15));
          await _decode(batch);
          offset = end;
        }
        submission['samples'] = trip.liveSamples.sublist(offset);
      } else {
        submission.remove('samples');
      }
    }
    final response = await http
        .post(
          _uri(
            base,
            trip.fare.oneDropMmk != null && trip.departedAt != null
                ? '/driver/active-trips/${trip.id}/finish'
                : '/driver/trips',
          ),
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $credential',
          },
          body: jsonEncode(submission),
        )
        .timeout(const Duration(seconds: 15));
    await _decode(response);
    await ActiveTripService.clearNative(trip.id);
  }

  Future<Json> tools(String base, String credential) async {
    final response = await http
        .get(
          _uri(base, '/driver/tools'),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $credential',
          },
        )
        .timeout(const Duration(seconds: 10));
    return _decode(response);
  }

  Future<Json> history(String base, String credential, int page) async {
    final response = await http
        .get(
          _uri(base, '/driver/trips?page=$page'),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $credential',
          },
        )
        .timeout(const Duration(seconds: 15));
    return _decode(response);
  }

  Future<List<TripPoint>> tripPoints(
    String base,
    String credential,
    String id,
  ) async {
    final response = await http
        .get(
          _uri(base, '/driver/trips/$id/points'),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $credential',
          },
        )
        .timeout(const Duration(seconds: 15));
    final data = await _decode(response);
    return (data['points'] as List)
        .map(
          (item) => TripPoint.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<void> readAnnouncement(String base, String credential, int id) async {
    final response = await http
        .post(
          _uri(base, '/driver/announcements/$id/read'),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $credential',
          },
        )
        .timeout(const Duration(seconds: 10));
    await _decode(response);
  }
}
