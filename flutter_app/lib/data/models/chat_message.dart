import 'package:flutter/foundation.dart';

import 'robot_command.dart';
import 'robot_device.dart';

abstract final class ChatSenders {
  static const String user = 'user';
  static const String robot = 'robot';
  static const String flutterTts = 'flutter_tts';
}

/// DTO matching `ChatMessageSerializer` from `devfady1/allabort`.
@immutable
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.deviceId,
    required this.sender,
    required this.text,
    this.audioUrl,
    this.mood = RobotMoods.defaultMood,
    this.latencyMs,
    required this.createdAt,
  });

  final String id;
  final String deviceId;
  final String sender;
  final String text;
  final String? audioUrl;
  final String mood;
  final int? latencyMs;
  final DateTime createdAt;

  bool get isUser => sender == ChatSenders.user;
  bool get isRobot => sender == ChatSenders.robot;
  bool get isRemoteTts => sender == ChatSenders.flutterTts;

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final rawAudio = json['audio_url']?.toString();
    return ChatMessage(
      id: (json['id'] ?? '').toString(),
      deviceId: (json['device_id'] ?? '').toString(),
      sender: (json['sender'] ?? ChatSenders.user).toString(),
      text: (json['text'] ?? '').toString(),
      audioUrl: (rawAudio != null && rawAudio.trim().isNotEmpty)
          ? rawAudio.trim()
          : null,
      mood: (json['mood'] ?? RobotMoods.defaultMood).toString().toUpperCase(),
      latencyMs: (json['latency_ms'] as num?)?.toInt(),
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

/// DTO matching `ChatInteractionResponseSerializer`.
@immutable
class ChatInteractionResponse {
  const ChatInteractionResponse({
    this.userMessage,
    this.robotMessage,
    this.command,
    required this.device,
  });

  final ChatMessage? userMessage;
  final ChatMessage? robotMessage;
  final RobotCommand? command;
  final RobotDevice device;

  factory ChatInteractionResponse.fromJson(Map<String, dynamic> json) {
    return ChatInteractionResponse(
      userMessage: json['user_message'] is Map<String, dynamic>
          ? ChatMessage.fromJson(json['user_message'] as Map<String, dynamic>)
          : null,
      robotMessage: json['robot_message'] is Map<String, dynamic>
          ? ChatMessage.fromJson(json['robot_message'] as Map<String, dynamic>)
          : null,
      command: json['command'] is Map<String, dynamic>
          ? RobotCommand.fromJson(json['command'] as Map<String, dynamic>)
          : null,
      device: RobotDevice.fromJson(
        (json['device'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }
}

/// DTO matching `ClearResultSerializer`.
@immutable
class ClearResult {
  const ClearResult({
    required this.deleted,
    this.filesRemoved,
  });

  final int deleted;
  final int? filesRemoved;

  factory ClearResult.fromJson(Map<String, dynamic> json) {
    return ClearResult(
      deleted: (json['deleted'] as num?)?.toInt() ?? 0,
      filesRemoved: (json['files_removed'] as num?)?.toInt(),
    );
  }
}
