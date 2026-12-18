import 'package:flutter/foundation.dart';

abstract final class CommandTypes {
  static const String setEyes = 'set_eyes';
  static const String playBuzzer = 'play_buzzer';
  static const String speakText = 'speak_text';
  static const String syncConfig = 'sync_config';
  static const String reboot = 'reboot';

  static const List<String> all = [
    setEyes,
    playBuzzer,
    speakText,
    syncConfig,
    reboot,
  ];
}

abstract final class CommandStatuses {
  static const String pending = 'pending';
  static const String sent = 'sent';
  static const String ack = 'ack';
  static const String failed = 'failed';

  static const List<String> all = [pending, sent, ack, failed];
}

/// DTO matching `RobotCommandSerializer` from `devfady1/allabort`.
@immutable
class RobotCommand {
  const RobotCommand({
    required this.id,
    required this.deviceId,
    required this.commandType,
    this.payload = const {},
    this.status = CommandStatuses.pending,
    this.responseData,
    required this.createdAt,
    this.executedAt,
  });

  final String id;
  final String deviceId;
  final String commandType;
  final Map<String, dynamic> payload;
  final String status;
  final dynamic responseData;
  final DateTime createdAt;
  final DateTime? executedAt;

  String get shortId => id.length > 8 ? '${id.substring(0, 8)}…' : id;

  int? get executionDeltaMs {
    if (executedAt == null) return null;
    final ms = executedAt!.difference(createdAt).inMilliseconds;
    return ms < 0 ? 0 : ms;
  }

  String get payloadSummary {
    switch (commandType) {
      case CommandTypes.setEyes:
        final mood = payload['mood'] ?? 'DEFAULT';
        final cur = payload['curiosity'];
        return cur != null ? '$mood · curiosity: $cur' : '$mood';
      case CommandTypes.playBuzzer:
        final freq = payload['freq'];
        final dur = payload['duration_ms'];
        if (freq != null && dur != null) return '$freq Hz · $dur ms';
        return payload['pattern']?.toString() ?? 'buzzer';
      case CommandTypes.speakText:
        return payload['text']?.toString() ?? '';
      case CommandTypes.syncConfig:
        return payload['tts_voice']?.toString() ?? 'Configuration sync';
      case CommandTypes.reboot:
        return 'Hardware reboot request';
      default:
        return payload.isEmpty ? '—' : payload.toString();
    }
  }

  factory RobotCommand.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    return RobotCommand(
      id: (json['id'] ?? '').toString(),
      deviceId: (json['device_id'] ?? '').toString(),
      commandType: (json['command_type'] ?? '').toString(),
      payload: rawPayload is Map<String, dynamic>
          ? rawPayload
          : (rawPayload is Map
              ? rawPayload.map((k, v) => MapEntry(k.toString(), v))
              : const {}),
      status: (json['status'] ?? CommandStatuses.pending).toString().toLowerCase(),
      responseData: json['response_data'],
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
      executedAt: json['executed_at'] != null
          ? DateTime.tryParse(json['executed_at'].toString())
          : null,
    );
  }
}
