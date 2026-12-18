import 'dart:async';

import 'package:allabort_app/app/theme/app_theme.dart';
import 'package:allabort_app/core/storage/app_preferences.dart';
import 'package:allabort_app/data/api/chat_repository.dart';
import 'package:allabort_app/data/api/device_repository.dart';
import 'package:allabort_app/data/models/chat_message.dart';
import 'package:allabort_app/data/models/paginated_response.dart';
import 'package:allabort_app/data/models/robot_device.dart';
import 'package:allabort_app/features/chat/controllers/chat_audio_controller.dart';
import 'package:allabort_app/features/chat/controllers/chat_controller.dart';
import 'package:allabort_app/features/chat/pages/chat_page.dart';
import 'package:allabort_app/features/chat/widgets/chat_message_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../devices/devices_test.dart';

class FakeAudioBackend implements AudioPlayerBackend {
  final _pos = StreamController<Duration>.broadcast();
  final _dur = StreamController<Duration?>.broadcast();
  final _state = StreamController<PlayerState>.broadcast();

  final List<String> loadedUrls = [];
  int stopCount = 0;

  @override
  Stream<Duration> get positionStream => _pos.stream;

  @override
  Stream<Duration?> get durationStream => _dur.stream;

  @override
  Stream<PlayerState> get playerStateStream => _state.stream;

  @override
  Future<Duration?> setUrl(String url) async {
    loadedUrls.add(url);
    return const Duration(seconds: 3);
  }

  @override
  Future<void> play() async {
    _state.add(PlayerState(true, ProcessingState.ready));
  }

  @override
  Future<void> pause() async {
    _state.add(PlayerState(false, ProcessingState.ready));
  }

  @override
  Future<void> stop() async {
    stopCount++;
    _state.add(PlayerState(false, ProcessingState.idle));
  }

  @override
  Future<void> seek(Duration position) async {
    _pos.add(position);
  }

  @override
  Future<void> dispose() async {
    await _pos.close();
    await _dur.close();
    await _state.close();
  }
}

class FakeChatRepository implements ChatRepository {
  final List<ChatMessage> stored = [];
  int clearCalls = 0;

  @override
  Future<PaginatedResponse<ChatMessage>> listMessages(
    String deviceId, {
    String? sender,
    int page = 1,
    int pageSize = 20,
  }) async {
    final items = sender == null
        ? List<ChatMessage>.from(stored)
        : stored.where((m) => m.sender == sender).toList();
    return PaginatedResponse(count: items.length, results: items);
  }

  @override
  Future<ChatInteractionResponse> sendMessage(
    String deviceId, {
    required String text,
    String sender = ChatSenders.user,
    String? voice,
  }) async {
    final now = DateTime.now();
    if (sender == ChatSenders.flutterTts) {
      final ttsMsg = ChatMessage(
        id: 'msg-tts-${stored.length + 1}',
        deviceId: deviceId,
        sender: ChatSenders.flutterTts,
        text: text,
        audioUrl: '/media/chats/tts_1.wav',
        mood: 'DEFAULT',
        latencyMs: 310,
        createdAt: now,
      );
      stored.add(ttsMsg);
      return ChatInteractionResponse(
        robotMessage: ttsMsg,
        device: RobotDevice(deviceId: deviceId, name: 'Allabort Desk'),
      );
    }

    final userMsg = ChatMessage(
      id: 'msg-user-${stored.length + 1}',
      deviceId: deviceId,
      sender: ChatSenders.user,
      text: text,
      createdAt: now,
    );
    final robotMsg = ChatMessage(
      id: 'msg-robot-${stored.length + 2}',
      deviceId: deviceId,
      sender: ChatSenders.robot,
      text: 'أكيد يا صاحبي! نبدأ خطوة خطوة.',
      audioUrl: '/media/chats/ai_1.wav',
      mood: 'HAPPY',
      latencyMs: 640,
      createdAt: now.add(const Duration(milliseconds: 50)),
    );
    stored.addAll([userMsg, robotMsg]);
    return ChatInteractionResponse(
      userMessage: userMsg,
      robotMessage: robotMsg,
      device: RobotDevice(
        deviceId: deviceId,
        name: 'Allabort Desk',
        currentMood: 'HAPPY',
      ),
    );
  }

  @override
  Future<ClearResult> clearMessages(String deviceId) async {
    clearCalls++;
    final count = stored.length;
    stored.clear();
    return ClearResult(deleted: count, filesRemoved: 2);
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('Bidi RTL detection detects Arabic vs English independently', () {
    expect(ChatMessageBubble.isRtlText('إزيك يا لابورت؟'), isTrue);
    expect(ChatMessageBubble.isRtlText('Tell me a robotics fact.'), isFalse);
  });

  test('ChatController.upsertMessages deduplicates REST and WS UUIDs', () {
    final t = DateTime(2026, 12, 18, 10, 0);
    final m1 = ChatMessage(
      id: 'uuid-1',
      deviceId: 'robo-01',
      sender: 'robot',
      text: 'أهلاً',
      createdAt: t,
    );
    final m1WsDuplicate = ChatMessage(
      id: 'uuid-1',
      deviceId: 'robo-01',
      sender: 'robot',
      text: 'أهلاً',
      audioUrl: '/media/chats/a.wav',
      createdAt: t,
    );
    final merged = ChatController.upsertMessages([m1], [m1WsDuplicate]);
    expect(merged.length, 1);
    expect(merged.single.audioUrl, '/media/chats/a.wav');
  });

  testWidgets(
      'ChatPage sends AI & Speak-only messages, enforces exclusive audio playback, resolves relative audio URLs, and confirms clear',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'allabort_active_device_id': 'robo-01',
      'allabort_base_url': 'http://127.0.0.1:8000',
    });
    final prefs = await SharedPreferences.getInstance();
    final deviceRepo = FakeDeviceRepository(
      initialDevices: const [
        RobotDevice(deviceId: 'robo-01', name: 'Allabort Desk', isOnline: true),
      ],
    );
    final chatRepo = FakeChatRepository();
    final audioBackend = FakeAudioBackend();

    late ProviderContainer container;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          deviceRepositoryProvider.overrideWithValue(deviceRepo),
          chatRepositoryProvider.overrideWithValue(chatRepo),
          audioBackendFactoryProvider.overrideWithValue(() => audioBackend),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            container = ProviderScope.containerOf(context);
            return MaterialApp(
              theme: AppTheme.dark(),
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: ChatPage(
                onOpenSettings: () {},
                onOpenDevicesFleet: () {},
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Send AI question
    await tester.enterText(
      find.byKey(const Key('chat_composer_input')),
      'إزيك يا لابورت؟',
    );
    await tester.tap(find.byKey(const Key('chat_composer_send_button')));
    await tester.pumpAndSettle();

    expect(find.text('إزيك يا لابورت؟'), findsOneWidget);
    expect(find.text('أكيد يا صاحبي! نبدأ خطوة خطوة.'), findsOneWidget);

    // 2. Switch to Speak-only mode and send TTS message
    await tester.tap(find.byKey(const Key('composer_mode_speak_only')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('chat_composer_input')),
      'صباح الفل!',
    );
    await tester.tap(find.byKey(const Key('chat_composer_send_button')));
    await tester.pumpAndSettle();

    expect(find.text('صباح الفل!'), findsOneWidget);

    // 3. Verify exclusive audio playback & relative URL normalization
    final robotMsgId = chatRepo.stored[1].id;
    final ttsMsgId = chatRepo.stored[2].id;

    await tester.tap(find.byKey(Key('play_audio_$robotMsgId')));
    await tester.pumpAndSettle();
    expect(
      container.read(chatAudioControllerProvider).activeMessageId,
      robotMsgId,
    );
    expect(
      audioBackend.loadedUrls.last,
      'http://127.0.0.1:8000/media/chats/ai_1.wav',
    );

    // Tapping play on second bubble stops first and switches active lock
    await tester.tap(find.byKey(Key('play_audio_$ttsMsgId')));
    await tester.pumpAndSettle();
    expect(
      container.read(chatAudioControllerProvider).activeMessageId,
      ttsMsgId,
    );
    expect(audioBackend.stopCount, greaterThanOrEqualTo(2));
    expect(
      audioBackend.loadedUrls.last,
      'http://127.0.0.1:8000/media/chats/tts_1.wav',
    );

    // 4. Clear history requires confirmation
    final clearBtn = find.byKey(const Key('chat_clear_button'));
    await tester.ensureVisible(clearBtn);
    await tester.pumpAndSettle();
    await tester.tap(clearBtn);
    await tester.pumpAndSettle();
    expect(chatRepo.clearCalls, 0);

    await tester.tap(find.byKey(const Key('confirm_clear_chat_button')));
    await tester.pumpAndSettle();
    expect(chatRepo.clearCalls, 1);
    expect(find.text('صباح الفل!'), findsNothing);
  });
}
