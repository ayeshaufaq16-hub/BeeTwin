class Hive {
  const Hive({
    required this.id,
    required this.name,
    required this.status,
    required this.healthScore,
    this.location = '',
    this.createdAt,
  });

  final String id;
  final String name;
  final String status;
  final double healthScore;
  final String location;
  final DateTime? createdAt;

  factory Hive.fromJson(Map<String, dynamic> json) => Hive(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? 'Unnamed hive',
    status: json['status']?.toString() ?? 'Unknown',
    healthScore: _asDouble(json['health_score']),
    location: json['location']?.toString() ?? '',
    createdAt: _asDateTime(json['created_at']),
  );
}

class SensorReading {
  const SensorReading({
    this.id = '',
    this.hiveId = '',
    required this.temperature,
    required this.humidity,
    required this.weight,
    required this.soundActivity,
    required this.co2Level,
    required this.timestamp,
  });

  final String id;
  final String hiveId;
  final double temperature;
  final double humidity;
  final double weight;
  final double soundActivity;
  final double co2Level;
  final DateTime timestamp;

  factory SensorReading.fromJson(Map<String, dynamic> json) => SensorReading(
    id: json['id']?.toString() ?? '',
    hiveId: json['hive']?.toString() ?? json['hive_id']?.toString() ?? '',
    temperature: _asDouble(json['temperature']),
    humidity: _asDouble(json['humidity']),
    weight: _asDouble(json['weight']),
    soundActivity: _asDouble(json['sound_activity']),
    co2Level: _asDouble(json['co2_level']),
    timestamp:
        _asDateTime(json['timestamp']) ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );
}

/// A hive together with its most recent sensor reading.
class HiveReport {
  const HiveReport({required this.hive, this.latest});

  final Hive hive;
  final SensorReading? latest;

  factory HiveReport.fromJson(Map<String, dynamic> json) {
    final readings =
        (json['timeline'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(SensorReading.fromJson)
            .toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return HiveReport(
      hive: Hive.fromJson(json),
      latest: readings.isEmpty ? null : readings.last,
    );
  }
}

class Prediction {
  const Prediction({
    this.id = '',
    this.hiveId = '',
    this.predictedDate,
    required this.healthScore,
    required this.riskLevel,
    this.createdAt,
  });

  final String id;
  final String hiveId;
  final DateTime? predictedDate;
  final double healthScore;
  final String riskLevel;
  final DateTime? createdAt;

  factory Prediction.fromJson(Map<String, dynamic> json) => Prediction(
    id: json['id']?.toString() ?? '',
    hiveId: json['hive']?.toString() ?? json['hive_id']?.toString() ?? '',
    predictedDate: _asDateTime(json['predicted_date']),
    healthScore: _asDouble(json['health_score']),
    riskLevel: json['risk_level']?.toString() ?? 'Unknown',
    createdAt: _asDateTime(json['created_at']),
  );
}

class Alert {
  const Alert({
    required this.id,
    required this.hiveId,
    required this.type,
    required this.message,
    required this.severity,
    required this.timestamp,
    this.isRead = false,
  });

  final String id;
  final String hiveId;
  final String type;
  final String message;
  final String severity;
  final DateTime timestamp;
  final bool isRead;

  factory Alert.fromJson(Map<String, dynamic> json) => Alert(
    id: json['id']?.toString() ?? '',
    hiveId: json['hive']?.toString() ?? json['hive_id']?.toString() ?? '',
    type: json['alert_type']?.toString() ?? json['type']?.toString() ?? 'Alert',
    message: json['message']?.toString() ?? '',
    severity: json['severity']?.toString() ?? 'Info',
    timestamp:
        _asDateTime(json['timestamp']) ??
        DateTime.fromMillisecondsSinceEpoch(0),
    isRead: json['is_read'] as bool? ?? false,
  );
}

double _asDouble(dynamic value) => value is num ? value.toDouble() : 0;

DateTime? _asDateTime(dynamic value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value);
}
