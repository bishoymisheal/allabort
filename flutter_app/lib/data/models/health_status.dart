import 'package:flutter/foundation.dart';

/// DTO matching `HealthCheckSerializer` (`GET /api/v1/health/`).
@immutable
class HealthStatus {
  const HealthStatus({
    required this.status,
    required this.database,
    required this.channelLayer,
    this.timestamp,
  });

  final String status;
  final String database;
  final String channelLayer;
  final DateTime? timestamp;

  bool get isHealthy =>
      status.toLowerCase() == 'ok' && database.toLowerCase() == 'connected';

  factory HealthStatus.fromJson(Map<String, dynamic> json) {
    return HealthStatus(
      status: (json['status'] ?? 'unknown').toString(),
      database: (json['database'] ?? 'unknown').toString(),
      channelLayer: (json['channel_layer'] ?? 'none').toString(),
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString())
          : null,
    );
  }
}
