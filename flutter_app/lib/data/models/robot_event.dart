import 'package:flutter/foundation.dart';

abstract final class RobotEventTypes {
  static const String connected = 'connected';
  static const String disconnected = 'disconnected';
  static const String buttonPressed = 'button_pressed';
  static const String listening = 'listening';
  static const String thinking = 'thinking';
  static const String speaking = 'speaking';
  static const String commandAck = 'command_ack';
  static const String error = 'error';

  static const List<String> all = [
    connected,
    disconnected,
    buttonPressed,
    listening,
    thinking,
    speaking,
    commandAck,
    error,
  ];
}

/// DTO matching `RobotEventSerializer` from `devfady1/allabort`.
@immutable
class RobotEvent {
  const RobotEvent({
    required this.id,
    required this.deviceId,
    required this.eventType,
    required this.message,
    this.metadata = const {},
    required this.createdAt,
  });

  final String id;
  final String deviceId;
  final String eventType;
  final String message;
  final Map<String, dynamic> metadata;
  final DateTime createdAt;

  /// Distinguishes manual QA/diagnostic events logged from the app UI vs real hardware events.
  bool get isDebugEvent =>
      metadata['source'] == 'debug_ui' || metadata['debug'] == true;

  factory RobotEvent.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['metadata'];
    return RobotEvent(
      id: (json['id'] ?? '').toString(),
      deviceId: (json['device_id'] ?? '').toString(),
      eventType: (json['event_type'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      metadata: rawMeta is Map<String, dynamic>
          ? rawMeta
          : (rawMeta is Map
              ? rawMeta.map((k, v) => MapEntry(k.toString(), v))
              : const {}),
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}
