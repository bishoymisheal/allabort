import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/app_preferences.dart';
import '../../../data/api/api_client.dart';
import '../../../data/api/chat_repository.dart';
import '../../../data/models/chat_message.dart';
import '../../../data/ws/robot_ws_service.dart';
import '../../devices/controllers/devices_controller.dart';
import 'chat_audio_controller.dart';

enum ChatSenderFilter { all, voiceAi, remoteTts }

@immutable
class ChatState {
  const ChatState({
    this.messages = const [],
    this.filter = ChatSenderFilter.all,
    this.currentPage = 1,
    this.hasMore = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.isSending = false,
    this.pipelineState = 'idle',
    this.errorMessage,
  });

  final List<ChatMessage> messages;
  final ChatSenderFilter filter;
  final int currentPage;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;
  final bool isSending;
  final String pipelineState;
  final String? errorMessage;

  List<ChatMessage> get filteredMessages {
    switch (filter) {
      case ChatSenderFilter.all:
        return messages;
      case ChatSenderFilter.voiceAi:
        return messages
            .where(
              (m) =>
                  m.sender == ChatSenders.user || m.sender == ChatSenders.robot,
            )
            .toList();
      case ChatSenderFilter.remoteTts:
        return messages
            .where((m) => m.sender == ChatSenders.flutterTts)
            .toList();
    }
  }

  bool get showPipelineIndicator =>
      isSending ||
      pipelineState == 'listening' ||
      pipelineState == 'thinking' ||
      pipelineState == 'speaking';

  ChatState copyWith({
    List<ChatMessage>? messages,
    ChatSenderFilter? filter,
    int? currentPage,
    bool? hasMore,
    bool? isLoading,
    bool? isLoadingMore,
    bool? isSending,
    String? pipelineState,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      filter: filter ?? this.filter,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isSending: isSending ?? this.isSending,
      pipelineState: pipelineState ?? this.pipelineState,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ChatController extends StateNotifier<ChatState> {
  ChatController(this._ref) : super(const ChatState()) {
    _wsSub = _ref.read(robotWsProvider.notifier).events.listen(_handleWsEvent);
  }

  final Ref _ref;
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  int _loadToken = 0;
  String? _loadedDeviceId;

  ChatRepository get _repo => _ref.read(chatRepositoryProvider);

  /// Upserts messages by UUID `id` and sorts chronologically (oldest -> newest) for chat view.
  static List<ChatMessage> upsertMessages(
    List<ChatMessage> current,
    List<ChatMessage> incoming, {
    bool replaceAll = false,
  }) {
    final map = <String, ChatMessage>{};
    if (!replaceAll) {
      for (final m in current) {
        if (m.id.isNotEmpty) map[m.id] = m;
      }
    }
    for (final m in incoming) {
      if (m.id.isNotEmpty) map[m.id] = m;
    }
    final list = map.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  void _handleWsEvent(Map<String, dynamic> frame) {
    if (!mounted || _loadedDeviceId == null) return;
    final type = frame['type'];

    if (type == '_ws_reconnected') {
      loadForDevice(_loadedDeviceId, preserveFilter: true);
      return;
    }

    if (type == 'robot_state') {
      final rawState = (frame['state'] ?? 'idle').toString().toLowerCase();
      state = state.copyWith(pipelineState: rawState);
      return;
    }

    if (type == 'chat_message' && frame['message'] is Map<String, dynamic>) {
      final msg =
          ChatMessage.fromJson(frame['message'] as Map<String, dynamic>);
      if (msg.deviceId.isNotEmpty && msg.deviceId != _loadedDeviceId) return;
      state = state.copyWith(
        messages: upsertMessages(state.messages, [msg]),
        pipelineState: msg.isRobot ? 'idle' : state.pipelineState,
      );
    }
  }

  Future<void> loadForDevice(
    String? deviceId, {
    bool preserveFilter = false,
  }) async {
    final token = ++_loadToken;
    if (deviceId == null || deviceId.isEmpty) {
      _loadedDeviceId = null;
      await _ref.read(chatAudioControllerProvider.notifier).stopAll();
      state = const ChatState();
      return;
    }

    final switched = _loadedDeviceId != deviceId;
    _loadedDeviceId = deviceId;
    if (switched) {
      await _ref.read(chatAudioControllerProvider.notifier).stopAll();
    }

    state = ChatState(
      messages: switched ? const [] : state.messages,
      filter: preserveFilter || !switched ? state.filter : ChatSenderFilter.all,
      isLoading: true,
    );

    try {
      final senderParam = state.filter == ChatSenderFilter.remoteTts
          ? ChatSenders.flutterTts
          : null;
      final page = await _repo.listMessages(
        deviceId,
        sender: senderParam,
        page: 1,
        pageSize: 20,
      );
      if (!mounted || token != _loadToken || _loadedDeviceId != deviceId) {
        return;
      }
      state = state.copyWith(
        messages: upsertMessages(
          switched ? const [] : state.messages,
          page.results,
          replaceAll: switched,
        ),
        currentPage: 1,
        hasMore: page.hasMore,
        isLoading: false,
        clearError: true,
      );
    } on ApiException catch (e) {
      if (!mounted || token != _loadToken || _loadedDeviceId != deviceId) {
        return;
      }
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (e) {
      if (!mounted || token != _loadToken || _loadedDeviceId != deviceId) {
        return;
      }
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<void> setFilter(ChatSenderFilter filter) async {
    if (state.filter == filter) return;
    state = state.copyWith(filter: filter);
    if (filter == ChatSenderFilter.remoteTts && _loadedDeviceId != null) {
      await loadForDevice(_loadedDeviceId, preserveFilter: true);
    }
  }

  Future<void> loadOlderMessages() async {
    final deviceId = _loadedDeviceId;
    if (deviceId == null || state.isLoadingMore || !state.hasMore) return;
    final token = _loadToken;
    final nextPage = state.currentPage + 1;
    state = state.copyWith(isLoadingMore: true);

    try {
      final page = await _repo.listMessages(
        deviceId,
        page: nextPage,
        pageSize: 20,
      );
      if (!mounted || token != _loadToken || _loadedDeviceId != deviceId) {
        return;
      }
      state = state.copyWith(
        messages: upsertMessages(state.messages, page.results),
        currentPage: nextPage,
        hasMore: page.hasMore,
        isLoadingMore: false,
      );
    } catch (_) {
      if (!mounted || token != _loadToken) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<ChatInteractionResponse?> sendMessage({
    required String text,
    required bool speakOnly,
    String? voice,
  }) async {
    final deviceId = _loadedDeviceId;
    if (deviceId == null || text.trim().isEmpty) return null;
    final token = _loadToken;

    state = state.copyWith(
      isSending: true,
      pipelineState: speakOnly ? 'speaking' : 'thinking',
      clearError: true,
    );

    try {
      final res = await _repo.sendMessage(
        deviceId,
        text: text.trim(),
        sender: speakOnly ? ChatSenders.flutterTts : ChatSenders.user,
        voice: speakOnly ? voice : null,
      );
      if (!mounted || token != _loadToken || _loadedDeviceId != deviceId) {
        return null;
      }
      final incoming = <ChatMessage>[
        if (res.userMessage != null) res.userMessage!,
        if (res.robotMessage != null) res.robotMessage!,
      ];
      state = state.copyWith(
        messages: upsertMessages(state.messages, incoming),
        isSending: false,
        pipelineState: 'idle',
      );
      _ref.read(devicesControllerProvider.notifier).upsertLocalDevice(res.device);
      return res;
    } catch (e) {
      if (!mounted || token != _loadToken) rethrow;
      state = state.copyWith(
        isSending: false,
        pipelineState: 'idle',
      );
      rethrow;
    }
  }

  Future<ClearResult> clearHistory() async {
    final deviceId = _loadedDeviceId;
    if (deviceId == null) return const ClearResult(deleted: 0, filesRemoved: 0);
    await _ref.read(chatAudioControllerProvider.notifier).stopAll();
    final res = await _repo.clearMessages(deviceId);
    if (mounted && _loadedDeviceId == deviceId) {
      state = state.copyWith(
        messages: const [],
        currentPage: 1,
        hasMore: false,
      );
    }
    return res;
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    super.dispose();
  }
}

final chatControllerProvider =
    StateNotifierProvider<ChatController, ChatState>((ref) {
  final controller = ChatController(ref);
  ref.listen<String?>(
    appPreferencesProvider.select((s) => s.activeDeviceId),
    (_, nextId) => controller.loadForDevice(nextId),
    fireImmediately: true,
  );
  return controller;
});
