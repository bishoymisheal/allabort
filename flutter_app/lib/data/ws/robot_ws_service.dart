import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/storage/app_preferences.dart';

enum WsConnectionStatus { disconnected, connecting, connected, reconnecting }

class RobotWsState {
  const RobotWsState({
    this.status = WsConnectionStatus.disconnected,
    this.deviceId,
    this.lastEvent,
    this.reconnectAttempts = 0,
  });

  final WsConnectionStatus status;
  final String? deviceId;
  final Map<String, dynamic>? lastEvent;
  final int reconnectAttempts;

  bool get isConnected => status == WsConnectionStatus.connected;

  RobotWsState copyWith({
    WsConnectionStatus? status,
    String? deviceId,
    bool clearDevice = false,
    Map<String, dynamic>? lastEvent,
    int? reconnectAttempts,
  }) {
    return RobotWsState(
      status: status ?? this.status,
      deviceId: clearDevice ? null : (deviceId ?? this.deviceId),
      lastEvent: lastEvent ?? this.lastEvent,
      reconnectAttempts: reconnectAttempts ?? this.reconnectAttempts,
    );
  }
}

/// Shared `/ws/app/<device_id>/` WebSocket service with exponential backoff reconnect (1s → 30s).
class RobotWebSocketNotifier extends StateNotifier<RobotWsState> {
  RobotWebSocketNotifier(this._ref) : super(const RobotWsState());

  final Ref _ref;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  int _sessionToken = 0;

  final _eventsController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get events => _eventsController.stream;

  void connect(String deviceId) {
    final trimmed = deviceId.trim();
    if (trimmed.isEmpty) {
      disconnect();
      return;
    }
    if (state.deviceId == trimmed &&
        (state.status == WsConnectionStatus.connected ||
            state.status == WsConnectionStatus.connecting)) {
      return;
    }

    _teardown();
    _sessionToken++;
    final currentToken = _sessionToken;
    state = RobotWsState(
      status: WsConnectionStatus.connecting,
      deviceId: trimmed,
      reconnectAttempts: 0,
    );
    _openSocket(trimmed, currentToken);
  }

  void _openSocket(String deviceId, int token) {
    if (!mounted || token != _sessionToken) return;

    final prefs = _ref.read(appPreferencesProvider);
    final uri = Uri.parse('${prefs.wsOrigin}/ws/app/$deviceId/');

    try {
      final channel = WebSocketChannel.connect(uri);
      _channel = channel;

      _subscription = channel.stream.listen(
        (raw) {
          if (!mounted || token != _sessionToken) return;
          if (state.status != WsConnectionStatus.connected) {
            final wasReconnecting =
                state.status == WsConnectionStatus.reconnecting ||
                state.reconnectAttempts > 0;
            state = state.copyWith(
              status: WsConnectionStatus.connected,
              reconnectAttempts: 0,
            );
            if (wasReconnecting) {
              _eventsController.add({
                'type': '_ws_reconnected',
                'device_id': deviceId,
              });
            }
          }
          if (raw is String) {
            try {
              final decoded = jsonDecode(raw);
              if (decoded is Map<String, dynamic>) {
                state = state.copyWith(lastEvent: decoded);
                _eventsController.add(decoded);
              }
            } catch (_) {
              // Ignore malformed JSON frames
            }
          }
        },
        onError: (_) {
          if (!mounted || token != _sessionToken) return;
          _scheduleReconnect(deviceId, token);
        },
        onDone: () {
          if (!mounted || token != _sessionToken) return;
          _scheduleReconnect(deviceId, token);
        },
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleReconnect(deviceId, token);
    }
  }

  void _scheduleReconnect(String deviceId, int token) {
    if (!mounted || token != _sessionToken) return;
    _subscription?.cancel();
    _subscription = null;
    _channel = null;

    final autoReconnect = _ref.read(appPreferencesProvider).autoReconnect;
    if (!autoReconnect) {
      state = state.copyWith(status: WsConnectionStatus.disconnected);
      return;
    }

    final attempt = state.reconnectAttempts + 1;
    final delaySeconds = math.min(30, math.pow(2, attempt - 1).toInt());
    state = state.copyWith(
      status: WsConnectionStatus.reconnecting,
      reconnectAttempts: attempt,
    );

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      _openSocket(deviceId, token);
    });
  }

  void disconnect() {
    _sessionToken++;
    _teardown();
    state = const RobotWsState(status: WsConnectionStatus.disconnected);
  }

  /// Sends a JSON control frame over `/ws/app/<device_id>/`.
  /// Returns `true` if sent over an active socket, `false` if caller should use REST fallback.
  bool sendFrame(Map<String, dynamic> frame) {
    if (_channel == null || state.status != WsConnectionStatus.connected) {
      return false;
    }
    try {
      _channel!.sink.add(jsonEncode(frame));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Re-establishes the socket when returning from background (`AppLifecycleState.resumed`).
  void ensureConnected() {
    final activeId = _ref.read(appPreferencesProvider).activeDeviceId;
    if (activeId == null || activeId.isEmpty) return;
    if (state.status == WsConnectionStatus.disconnected ||
        state.status == WsConnectionStatus.reconnecting ||
        state.deviceId != activeId) {
      connect(activeId);
    }
  }

  void _teardown() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _subscription?.cancel();
    _subscription = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
  }

  @override
  void dispose() {
    _teardown();
    _eventsController.close();
    super.dispose();
  }
}

final robotWsProvider =
    StateNotifierProvider<RobotWebSocketNotifier, RobotWsState>((ref) {
  return RobotWebSocketNotifier(ref);
});
