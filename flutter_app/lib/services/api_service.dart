import 'dart:convert';

import 'package:http/http.dart' as http;

/// The Raspberry Pi Flask API is the source of truth for plants and watering.
/// Override the address when starting Flutter with:
/// --dart-define=SMARTPLANT_API_URL=http://192.168.1.172:5000
class ApiService {
  static const String baseUrl = String.fromEnvironment(
    'SMARTPLANT_API_URL',
    defaultValue: 'http://192.168.1.172:5000',
  );

  static String? _token;
  static bool get isSignedIn => _token != null;

  static String _id(String id) => Uri.encodeComponent(id);

  static Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{'Accept': 'application/json'};
    if (_token != null) headers['Authorization'] = 'Bearer $_token';
    if (body != null) headers['Content-Type'] = 'application/json';

    final payload = body == null ? null : jsonEncode(body);
    late final http.Response response;
    try {
      switch (method) {
        case 'GET':
          response = await http.get(uri, headers: headers)
              .timeout(const Duration(seconds: 12));
          break;
        case 'POST':
          response = await http.post(uri, headers: headers, body: payload)
              .timeout(const Duration(seconds: 12));
          break;
        case 'PATCH':
          response = await http.patch(uri, headers: headers, body: payload)
              .timeout(const Duration(seconds: 12));
          break;
        case 'DELETE':
          response = await http.delete(uri, headers: headers)
              .timeout(const Duration(seconds: 12));
          break;
        default:
          throw StateError('Unsupported request method: $method');
      }
    } catch (e) {
      throw Exception('Cannot reach Raspberry Pi at $baseUrl. '
          'Check that Flask is running and both devices are on the same Wi-Fi. $e');
    }

    dynamic data;
    try {
      data = response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
    } catch (_) {
      throw Exception('Unexpected response from Raspberry Pi (HTTP ${response.statusCode}).');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = 'HTTP ${response.statusCode}';
      if (data is Map && data['error'] != null) message = '${data['error']}';
      if (response.statusCode == 401 && _token != null) {
        message = '$message. Log out and sign in again if your session expired.';
      }
      throw Exception(message);
    }
    return data;
  }

  static Future<void> login(String username, String password) async {
    _token = null;
    final result = Map<String, dynamic>.from(await _request(
      'POST', '/api/login',
      body: {'username': username.trim(), 'password': password},
    ) as Map);
    final token = result['access_token']?.toString();
    if (token == null || token.isEmpty) {
      throw Exception('Login response did not include an access token.');
    }
    _token = token;
  }

  static void logout() => _token = null;

  static Future<Map<String, dynamic>> getHealth() async =>
      Map<String, dynamic>.from(await _request('GET', '/api/health') as Map);

  static Future<List<Map<String, dynamic>>> getPlants() async =>
      (await _request('GET', '/api/plants') as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();

  static Future<Map<String, dynamic>> createPlant(Map<String, dynamic> plant) async =>
      Map<String, dynamic>.from(await _request('POST', '/api/plants', body: plant) as Map);

  static Future<Map<String, dynamic>> updatePlant(
    String id, Map<String, dynamic> fields,
  ) async => Map<String, dynamic>.from(
      await _request('PATCH', '/api/plants/${_id(id)}', body: fields) as Map);

  static Future<void> deletePlant(String id) async =>
      _request('DELETE', '/api/plants/${_id(id)}').then((_) {});

  static Future<Map<String, dynamic>> getMoisture(String id) async =>
      Map<String, dynamic>.from(await _request(
        'GET', '/api/moisture?plant_id=${_id(id)}',
      ) as Map);

  static Future<Map<String, dynamic>> waterPlant(String id) async =>
      Map<String, dynamic>.from(await _request(
        'POST', '/api/water',
        body: {'plant_id': id, 'duration_seconds': 1},
      ) as Map);

  static Future<Map<String, dynamic>> simulateMoisture(String id, int percentage) async =>
      Map<String, dynamic>.from(await _request(
        'POST', '/api/simulate',
        body: {'plant_id': id, 'moisture': percentage},
      ) as Map);

  static Future<Map<String, dynamic>> checkAutomation() async =>
      Map<String, dynamic>.from(await _request(
        'POST', '/api/automation/check',
      ) as Map);

  static Future<List<Map<String, dynamic>>> getHistory() async =>
      (await _request('GET', '/api/history') as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
}
