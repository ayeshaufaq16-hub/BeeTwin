import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class MLService {
  static const androidBaseUrl = 'http://10.0.2.2:8000';
  static const localBaseUrl = 'http://127.0.0.1:8000';
  static const _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static String get baseUrl => _envBaseUrl.isNotEmpty
      ? _envBaseUrl
      : (!kIsWeb && defaultTargetPlatform == TargetPlatform.android
            ? androidBaseUrl
            : localBaseUrl);

  static Future<Map<String, dynamic>> getHiveRisk(
    Map<String, double> sensorData,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/hive-prediction/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(sensorData),
    );

    if (response.statusCode != 200) {
      throw Exception('Hive risk request failed (${response.statusCode})');
    }

    return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  }

  static Future<Map<String, dynamic>> runHiveSimulation(
    String hiveId,
    Map<String, double> sensorData,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/hives/$hiveId/simulate/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(sensorData),
    );

    if (response.statusCode != 200) {
      throw Exception('Hive simulation failed (${response.statusCode})');
    }

    return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
  }
}
