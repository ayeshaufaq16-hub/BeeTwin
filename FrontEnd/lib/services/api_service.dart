import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

class ApiService {
  static const androidBaseUrl = 'http://10.0.2.2:8000';
  static const iosBaseUrl = 'http://127.0.0.1:8000';

  static Future<void> initializeSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('bee_twin_session');
    if (token != null && token.isNotEmpty) {
      // Session is represented by the cookie jar on the backend. For this MVP,
      // app state is reset on reload and login is revalidated server-side.
      return;
    }
  }

  static String get baseUrl {
    const envUrl = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: '',
    );
    if (envUrl.isNotEmpty) {
      return envUrl;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return androidBaseUrl;
    }
    return iosBaseUrl;
  }

  Future<List<Hive>> getHives() async {
    final response = await http.get(Uri.parse('$baseUrl/api/hives/'));
    _ensureSuccess(response);
    final payload = jsonDecode(response.body);
    final items = payload is List ? payload : payload['results'] as List? ?? [];
    return items.whereType<Map<String, dynamic>>().map(Hive.fromJson).toList();
  }

  Future<List<HiveReport>> getHiveReports() async {
    final response = await http.get(Uri.parse('$baseUrl/api/hives/'));
    _ensureSuccess(response);
    final payload = jsonDecode(response.body);
    final items = payload is List ? payload : payload['results'] as List? ?? [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(HiveReport.fromJson)
        .toList();
  }

  Future<Map<String, dynamic>> login(String username, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/login/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'username': username.trim(),
        'password': password,
      }),
    );
    _ensureSuccess(response);
    return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  }

  Future<Map<String, dynamic>> getCurrentUser() async {
    final response = await http.get(Uri.parse('$baseUrl/api/me/'));
    _ensureSuccess(response);
    return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  }

  Future<void> logout() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/logout/'),
    );
    _ensureSuccess(response);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('bee_twin_authenticated');
    await prefs.remove('bee_twin_session');
  }

  Future<Map<String, dynamic>> getHiveStatus(String hiveId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/hives/$hiveId/current_status/'),
    );
    _ensureSuccess(response);
    return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  }

  Future<List<Alert>> getAlerts() async {
    final response = await http.get(Uri.parse('$baseUrl/api/alerts/'));
    _ensureSuccess(response);
    final payload = jsonDecode(response.body);
    final items = payload is List ? payload : payload['results'] as List? ?? [];
    return items.whereType<Map<String, dynamic>>().map(Alert.fromJson).toList();
  }

  Future<List<Prediction>> getPredictions() async {
    final response = await http.get(Uri.parse('$baseUrl/api/predictions/'));
    _ensureSuccess(response);
    final payload = jsonDecode(response.body);
    final items = payload is List ? payload : payload['results'] as List? ?? [];
    return items.whereType<Map<String, dynamic>>().map(Prediction.fromJson).toList();
  }

  Future<List<SensorReading>> getSensorReadings() async {
    final response = await http.get(Uri.parse('$baseUrl/api/sensor-readings/'));
    _ensureSuccess(response);
    final payload = jsonDecode(response.body);
    final items = payload is List ? payload : payload['results'] as List? ?? [];
    return items.whereType<Map<String, dynamic>>().map(SensorReading.fromJson).toList();
  }

  Future<Map<String, dynamic>> runSimulation(
    String hiveId,
    double temp,
    double humidity,
    double weight,
    double sound,
    double co2,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/hives/$hiveId/simulate/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'temperature': temp,
        'humidity': humidity,
        'weight': weight,
        'sound': sound,
        'co2': co2,
      }),
    );
    _ensureSuccess(response);
    return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  }

  Future<Map<String, dynamic>> runVisionInspection(
    List<int> imageBytes, {
    String filename = 'sample_hive.jpg',
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/vision-inspection/'),
    );
    request.files.add(
      http.MultipartFile.fromBytes(
        'image',
        imageBytes,
        filename: filename,
      ),
    );
    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    _ensureSuccess(response);
    return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  }

  Future<Map<String, dynamic>> runVideoAnalysis(double time) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/hive-video-analysis/?time=$time'),
    );
    _ensureSuccess(response);
    return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  }

  void _ensureSuccess(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'API request failed (${response.statusCode}): ${response.body}',
      );
    }
  }
}
