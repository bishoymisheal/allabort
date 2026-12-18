import 'package:flutter/foundation.dart';

/// Valid mood values matching Django `RobotDevice.Mood`.
abstract final class RobotMoods {
  static const String defaultMood = 'DEFAULT';
  static const String happy = 'HAPPY';
  static const String angry = 'ANGRY';
  static const String tired = 'TIRED';

  static const List<String> all = [defaultMood, happy, angry, tired];
}

@immutable
class VoicePreset {
  const VoicePreset({
    required this.id,
    required this.labelEn,
    required this.labelAr,
    required this.shortLabel,
  });

  final String id;
  final String labelEn;
  final String labelAr;
  final String shortLabel;

  String label({required bool isArabic}) => isArabic ? labelAr : labelEn;
}

abstract final class VoicePresets {
  static const String defaultVoice = 'ar-EG-SalmaNeural';

  static const List<VoicePreset> all = [
    VoicePreset(
      id: 'ar-EG-SalmaNeural',
      labelEn: 'ar-EG-SalmaNeural · Egyptian Arabic (Female, Default)',
      labelAr: 'ar-EG-SalmaNeural · عربي مصري (أنثى، افتراضي)',
      shortLabel: 'ar-EG-Salma',
    ),
    VoicePreset(
      id: 'ar-EG-ShakirNeural',
      labelEn: 'ar-EG-ShakirNeural · Egyptian Arabic (Male)',
      labelAr: 'ar-EG-ShakirNeural · عربي مصري (ذكر)',
      shortLabel: 'ar-EG-Shakir',
    ),
    VoicePreset(
      id: 'ar-SA-ZariyahNeural',
      labelEn: 'ar-SA-ZariyahNeural · Saudi Arabic (Female)',
      labelAr: 'ar-SA-ZariyahNeural · عربي سعودي (أنثى)',
      shortLabel: 'ar-SA-Zariyah',
    ),
    VoicePreset(
      id: 'ar-SA-HamedNeural',
      labelEn: 'ar-SA-HamedNeural · Saudi Arabic (Male)',
      labelAr: 'ar-SA-HamedNeural · عربي سعودي (ذكر)',
      shortLabel: 'ar-SA-Hamed',
    ),
    VoicePreset(
      id: 'en-US-JennyNeural',
      labelEn: 'en-US-JennyNeural · English US (Female)',
      labelAr: 'en-US-JennyNeural · إنجليزي أمريكي (أنثى)',
      shortLabel: 'en-US-Jenny',
    ),
    VoicePreset(
      id: 'en-US-GuyNeural',
      labelEn: 'en-US-GuyNeural · English US (Male)',
      labelAr: 'en-US-GuyNeural · إنجليزي أمريكي (ذكر)',
      shortLabel: 'en-US-Guy',
    ),
  ];

  static bool isPreset(String voiceId) => all.any((v) => v.id == voiceId);

  static String shortName(String voiceId) {
    for (final v in all) {
      if (v.id == voiceId) return v.shortLabel;
    }
    return voiceId.replaceAll('Neural', '');
  }
}

@immutable
class PersonaPreset {
  const PersonaPreset({
    required this.key,
    required this.labelEn,
    required this.labelAr,
    required this.prompt,
  });

  final String key;
  final String labelEn;
  final String labelAr;
  final String prompt;

  String label({required bool isArabic}) => isArabic ? labelAr : labelEn;
}

abstract final class PersonaPresets {
  static const String defaultPrompt =
      'You are Allabort, a warm, witty, and helpful miniature desktop AI companion robot. '
      'Respond naturally in Egyptian Arabic or English. Keep replies concise, conversational, '
      'and easy to speak aloud without markdown or emojis.';

  static const List<PersonaPreset> all = [
    PersonaPreset(
      key: 'friendly',
      labelEn: 'Friendly',
      labelAr: 'صديق ودود',
      prompt: defaultPrompt,
    ),
    PersonaPreset(
      key: 'storyteller',
      labelEn: 'Storyteller',
      labelAr: 'راوي قصص',
      prompt:
          'You are a warm Arabic kids storyteller robot. Tell imaginative, gentle, age-appropriate '
          'short stories in simple Egyptian Arabic with expressive pauses and positive morals.',
    ),
    PersonaPreset(
      key: 'focus_coach',
      labelEn: 'Focus coach',
      labelAr: 'مدرب تركيز',
      prompt:
          'You are a calm productivity and study focus coach. Help the user break tasks into '
          'small steps, stay motivated, and run short focus sprints in concise spoken sentences.',
    ),
    PersonaPreset(
      key: 'tech_geek',
      labelEn: 'Tech geek',
      labelAr: 'خبير تقنية',
      prompt:
          'You are an enthusiastic robotics, embedded systems, and AI geek companion. Explain '
          'engineering concepts clearly and concisely in spoken Egyptian Arabic or English.',
    ),
  ];
}

/// DTO matching `RobotDeviceSerializer` from `devfady1/allabort`.
@immutable
class RobotDevice {
  const RobotDevice({
    required this.deviceId,
    required this.name,
    this.apiToken = '',
    this.systemPrompt = PersonaPresets.defaultPrompt,
    this.ttsVoice = VoicePresets.defaultVoice,
    this.volume = 80,
    this.currentMood = RobotMoods.defaultMood,
    this.curiosity = false,
    this.isOnline = false,
    this.lastSeen,
    this.createdAt,
    this.updatedAt,
  });

  final String deviceId;
  final String name;
  final String apiToken;
  final String systemPrompt;
  final String ttsVoice;
  final int volume;
  final String currentMood;
  final bool curiosity;
  final bool isOnline;
  final DateTime? lastSeen;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory RobotDevice.fromJson(Map<String, dynamic> json) {
    return RobotDevice(
      deviceId: (json['device_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      apiToken: (json['api_token'] ?? '').toString(),
      systemPrompt:
          (json['system_prompt'] ?? PersonaPresets.defaultPrompt).toString(),
      ttsVoice: (json['tts_voice'] ?? VoicePresets.defaultVoice).toString(),
      volume: _parseInt(json['volume'], fallback: 80).clamp(0, 100),
      currentMood:
          (json['current_mood'] ?? RobotMoods.defaultMood).toString().toUpperCase(),
      curiosity: json['curiosity'] == true,
      isOnline: json['is_online'] == true,
      lastSeen: _parseDate(json['last_seen']),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }

  /// Merges a WebSocket `device_status` frame into this device, preserving fields
  /// not included in the WS frame (such as `api_token` and `system_prompt`).
  RobotDevice mergeDeviceStatus(Map<String, dynamic> wsFrame) {
    return copyWith(
      name: wsFrame['name']?.toString() ?? name,
      ttsVoice: wsFrame['tts_voice']?.toString() ?? ttsVoice,
      volume: wsFrame['volume'] != null
          ? _parseInt(wsFrame['volume'], fallback: volume).clamp(0, 100)
          : volume,
      currentMood: wsFrame['current_mood']?.toString().toUpperCase() ?? currentMood,
      curiosity: wsFrame['curiosity'] is bool
          ? wsFrame['curiosity'] as bool
          : curiosity,
      isOnline: wsFrame['is_online'] is bool
          ? wsFrame['is_online'] as bool
          : isOnline,
      lastSeen: wsFrame.containsKey('last_seen')
          ? _parseDate(wsFrame['last_seen'])
          : lastSeen,
      updatedAt: wsFrame.containsKey('updated_at')
          ? _parseDate(wsFrame['updated_at'])
          : updatedAt,
    );
  }

  RobotDevice copyWith({
    String? deviceId,
    String? name,
    String? apiToken,
    String? systemPrompt,
    String? ttsVoice,
    int? volume,
    String? currentMood,
    bool? curiosity,
    bool? isOnline,
    DateTime? lastSeen,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RobotDevice(
      deviceId: deviceId ?? this.deviceId,
      name: name ?? this.name,
      apiToken: apiToken ?? this.apiToken,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      ttsVoice: ttsVoice ?? this.ttsVoice,
      volume: volume ?? this.volume,
      currentMood: currentMood ?? this.currentMood,
      curiosity: curiosity ?? this.curiosity,
      isOnline: isOnline ?? this.isOnline,
      lastSeen: lastSeen ?? this.lastSeen,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static int _parseInt(dynamic value, {required int fallback}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    return DateTime.tryParse(value.toString());
  }
}

@immutable
class RobotDeviceCreateInput {
  const RobotDeviceCreateInput({
    required this.deviceId,
    required this.name,
    required this.ttsVoice,
    required this.volume,
    required this.systemPrompt,
    this.apiToken,
    this.currentMood = RobotMoods.defaultMood,
    this.curiosity = false,
  });

  final String deviceId;
  final String name;
  final String ttsVoice;
  final int volume;
  final String systemPrompt;
  final String? apiToken;
  final String currentMood;
  final bool curiosity;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'device_id': deviceId.trim(),
      'name': name.trim(),
      'tts_voice': ttsVoice.trim(),
      'volume': volume.clamp(0, 100),
      'system_prompt': systemPrompt.trim(),
      'current_mood': currentMood,
      'curiosity': curiosity,
    };
    if (apiToken != null && apiToken!.trim().isNotEmpty) {
      map['api_token'] = apiToken!.trim();
    }
    return map;
  }
}

@immutable
class RobotDeviceUpdateInput {
  const RobotDeviceUpdateInput({
    this.name,
    this.systemPrompt,
    this.ttsVoice,
    this.volume,
    this.currentMood,
    this.curiosity,
  });

  final String? name;
  final String? systemPrompt;
  final String? ttsVoice;
  final int? volume;
  final String? currentMood;
  final bool? curiosity;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (name != null) map['name'] = name!.trim();
    if (systemPrompt != null) map['system_prompt'] = systemPrompt!.trim();
    if (ttsVoice != null) map['tts_voice'] = ttsVoice!.trim();
    if (volume != null) map['volume'] = volume!.clamp(0, 100);
    if (currentMood != null) map['current_mood'] = currentMood;
    if (curiosity != null) map['curiosity'] = curiosity;
    return map;
  }
}
