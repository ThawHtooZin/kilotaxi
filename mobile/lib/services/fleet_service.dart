import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../data/models.dart';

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

  Future<Json> config(String base, String credential) async {
    final response = await http
        .get(
          _uri(base, '/driver/config'),
          headers: {
            'Accept': 'application/json',
            'X-Fare-Model': 'blocks-v1',
            'Authorization': 'Bearer $credential',
          },
        )
        .timeout(const Duration(seconds: 5));
    return _decode(response);
  }

  Future<Json> login(String base, String phone, String password) async {
    final response = await http
        .post(
          _uri(base, '/driver/login'),
          headers: {
            'Accept': 'application/json',
            'X-Fare-Model': 'blocks-v1',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'phone': phone, 'password': password}),
        )
        .timeout(const Duration(seconds: 12));
    return _decode(response);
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
    final response = await http
        .post(
          _uri(base, '/driver/trips'),
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $credential',
          },
          body: jsonEncode(trip.submission()),
        )
        .timeout(const Duration(seconds: 15));
    await _decode(response);
  }
}
