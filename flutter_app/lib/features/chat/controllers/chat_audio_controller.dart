import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

@immutable
class ChatAudioState {
  const ChatAudioState({
    this.activeMessageId,
    this.isPlaying = false,
    this.isBuffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
  });

  final String? activeMessageId;
  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration duration;

  double progressFor(String messageId) {
    if (activeMessageId != messageId || duration.inMilliseconds <= 0) {
      return 0;
    }
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }

  ChatAudioState copyWith({
    String? activeMessageId,
    bool clearActive = false,
    bool? isPlaying,
    bool? isBuffering,
    Duration? position,
    Duration? duration,
  }) {
    return ChatAudioState(
      activeMessageId:
          clearActive ? null : (activeMessageId ?? this.activeMessageId),
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      position: position ?? this.position,
      duration: duration ?? this.duration,
    );
  }
}

/// Thin gateway around `just_audio` so widget tests can verify exclusive playback cleanly.
abstract class AudioPlayerBackend {
  Stream<Duration> get positionStream;
  Stream<Duration?> get durationStream;
  Stream<PlayerState> get playerStateStream;

  Future<Duration?> setUrl(String url);
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> dispose();
}

class JustAudioBackend implements AudioPlayerBackend {
  final AudioPlayer _player = AudioPlayer();

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<Duration?> get durationStream => _player.durationStream;

  @override
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;

  @override
  Future<Duration?> setUrl(String url) => _player.setUrl(url);

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> dispose() => _player.dispose();
}

final audioBackendFactoryProvider = Provider<AudioPlayerBackend Function()>((ref) {
  return JustAudioBackend.new;
});

/// Exclusive single-active-player controller: playing a new message immediately stops any active one.
class ChatAudioController extends StateNotifier<ChatAudioState> {
  ChatAudioController(this._createBackend) : super(const ChatAudioState());

  final AudioPlayerBackend Function() _createBackend;
  AudioPlayerBackend? _backend;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration?>? _durSub;
  StreamSubscription<PlayerState>? _stateSub;

  AudioPlayerBackend _ensureBackend() {
    if (_backend != null) return _backend!;
    final b = _createBackend();
    _backend = b;
    _posSub = b.positionStream.listen((pos) {
      if (mounted) state = state.copyWith(position: pos);
    });
    _durSub = b.durationStream.listen((dur) {
      if (mounted && dur != null) state = state.copyWith(duration: dur);
    });
    _stateSub = b.playerStateStream.listen((ps) {
      if (!mounted) return;
      if (ps.processingState == ProcessingState.completed) {
        b.seek(Duration.zero);
        b.pause();
        state = state.copyWith(
          isPlaying: false,
          isBuffering: false,
          position: Duration.zero,
        );
      } else {
        final buffering = ps.processingState == ProcessingState.loading ||
            ps.processingState == ProcessingState.buffering;
        state = state.copyWith(
          isPlaying: ps.playing,
          isBuffering: buffering,
        );
      }
    });
    return b;
  }

  Future<void> togglePlay({
    required String messageId,
    required String resolvedUrl,
  }) async {
    if (resolvedUrl.isEmpty) return;
    final backend = _ensureBackend();

    // Same message currently active -> toggle pause/resume
    if (state.activeMessageId == messageId) {
      if (state.isPlaying) {
        state = state.copyWith(isPlaying: false);
        await backend.pause();
      } else {
        state = state.copyWith(isPlaying: true);
        await backend.play();
      }
      return;
    }

    // Different message -> enforce single-active-player lock
    try {
      await backend.stop();
    } catch (_) {}

    state = ChatAudioState(
      activeMessageId: messageId,
      isPlaying: true,
      isBuffering: true,
    );

    try {
      final dur = await backend.setUrl(resolvedUrl);
      if (!mounted || state.activeMessageId != messageId) return;
      state = state.copyWith(
        duration: dur ?? state.duration,
        isBuffering: false,
        isPlaying: true,
      );
      await backend.play();
    } catch (_) {
      if (!mounted || state.activeMessageId != messageId) return;
      state = state.copyWith(isPlaying: false, isBuffering: false);
    }
  }

  Future<void> seekRatio(String messageId, double ratio) async {
    if (state.activeMessageId != messageId ||
        state.duration.inMilliseconds <= 0) {
      return;
    }
    final targetMs =
        (state.duration.inMilliseconds * ratio.clamp(0.0, 1.0)).round();
    final target = Duration(milliseconds: targetMs);
    state = state.copyWith(position: target);
    try {
      await _backend?.seek(target);
    } catch (_) {}
  }

  Future<void> stopAll() async {
    state = const ChatAudioState();
    try {
      await _backend?.stop();
    } catch (_) {}
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _durSub?.cancel();
    _stateSub?.cancel();
    _backend?.dispose();
    super.dispose();
  }
}

final chatAudioControllerProvider =
    StateNotifierProvider<ChatAudioController, ChatAudioState>((ref) {
  return ChatAudioController(ref.watch(audioBackendFactoryProvider));
});
