import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/app_preferences.dart';
import '../../../data/api/api_client.dart';
import '../../../data/api/device_repository.dart';
import '../../../data/api/telemetry_repository.dart';
import '../../../data/models/robot_command.dart';
import '../../../data/models/robot_device.dart';
import '../../../data/ws/robot_ws_service.dart';
import '../../devices/controllers/devices_controller.dart';

enum CommandDeliveryState { idle, sending, sent, pending, ack, failed }

@immutable
class DashboardState {
  const DashboardState({
    this.device,
    this.isLoading = false,
    this.errorMessage,
    this.pipelineState = 'idle',
    this.spokenSnippet,
    this.lastPingMs,
    this.isPinging = false,
    this.commandDelivery = CommandDeliveryState.idle,
    this.lastCommandType,
    this.localVolume = 80,
  });

  final RobotDevice? device;
  final bool isLoading;
  final String? errorMessage;
  final String pipelineState;
  final String? spokenSnippet;
  final int? lastPingMs;
  final bool isPinging;
  final CommandDeliveryState commandDelivery;
  final String? lastCommandType;
  final int localVolume;

  DashboardState copyWith({
    RobotDevice? device,
    bool clearDevice = false,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    String? pipelineState,
    String? spokenSnippet,
    bool clearSnippet = false,
    int? lastPingMs,
    bool clearPing = false,
    bool? isPinging,
    CommandDeliveryState? commandDelivery,
    String? lastCommandType,
    int? localVolume,
  }) {
    return DashboardState(
      device: clearDevice ? null : (device ?? this.device),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      pipelineState: pipelineState ?? this.pipelineState,
      spokenSnippet:
          clearSnippet ? null : (spokenSnippet ?? this.spokenSnippet),
      lastPingMs: clearPing ? null : (lastPingMs ?? this.lastPingMs),
      isPinging: isPinging ?? this.isPinging,
      commandDelivery: commandDelivery ?? this.commandDelivery,
      lastCommandType: lastCommandType ?? this.lastCommandType,
      localVolume: localVolume ?? this.localVolume,
    );
  }
}

class DashboardController extends StateNotifier<DashboardState> {
  DashboardController(this._ref) : super(const DashboardState()) {
    _wsSub = _ref.read(robotWsProvider.notifier).events.listen(_handleWsEvent);
  }

  final Ref _ref;
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  Timer? _volumeDebounce;
  Timer? _pingTimeout;
  int _loadToken = 0;
  String? _loadedDeviceId;

  DeviceRepository get _deviceRepo => _ref.read(deviceRepositoryProvider);
  CommandsRepository get _cmdRepo => _ref.read(commandsRepositoryProvider);

  void _handleWsEvent(Map<String, dynamic> frame) {
    if (!mounted || _loadedDeviceId == null) return;
    final type = frame['type'];

    if (type == '_ws_reconnected') {
      loadDevice(_loadedDeviceId);
      return;
    }

    if (type == 'device_status') {
      final id = frame['device_id']?.toString();
      if (id != _loadedDeviceId) return;
      final current = state.device;
      if (current != null) {
        final merged = current.mergeDeviceStatus(frame);
        state = state.copyWith(
          device: merged,
          localVolume: merged.volume,
        );
      }
      return;
    }

    if (type == 'robot_state') {
      final rawState = (frame['state'] ?? 'idle').toString().toLowerCase();
      final text = frame['text']?.toString();
      final current = state.device;
      final updatedDevice = current?.copyWith(
        currentMood:
            frame['mood']?.toString().toUpperCase() ?? current.currentMood,
        curiosity: frame['curiosity'] is bool
            ? frame['curiosity'] as bool
            : current.curiosity,
      );
      state = state.copyWith(
        device: updatedDevice,
        pipelineState: rawState,
        spokenSnippet: rawState == 'speaking' && text != null && text.isNotEmpty
            ? text
            : state.spokenSnippet,
        clearSnippet: rawState == 'idle',
      );
      return;
    }

    if (type == 'ping_result') {
      final id = frame['device_id']?.toString();
      if (id != null && id != _loadedDeviceId) return;
      _pingTimeout?.cancel();
      final latency = (frame['latency_ms'] as num?)?.toInt();
      final online = frame['is_online'] == true;
      state = state.copyWith(
        isPinging: false,
        lastPingMs: latency,
        clearPing: !online || latency == null,
        device: state.device?.copyWith(isOnline: online),
      );
      return;
    }

    if (type == 'command_update' && frame['command'] is Map<String, dynamic>) {
      final cmd =
          RobotCommand.fromJson(frame['command'] as Map<String, dynamic>);
      if (cmd.deviceId.isNotEmpty && cmd.deviceId != _loadedDeviceId) return;
      final delivery = switch (cmd.status) {
        CommandStatuses.ack => CommandDeliveryState.ack,
        CommandStatuses.sent => CommandDeliveryState.sent,
        CommandStatuses.failed => CommandDeliveryState.failed,
        _ => CommandDeliveryState.pending,
      };
      if (delivery == CommandDeliveryState.ack) {
        HapticFeedback.lightImpact();
      }
      state = state.copyWith(
        commandDelivery: delivery,
        lastCommandType: cmd.commandType,
      );
    }
  }

  Future<void> loadDevice(String? deviceId) async {
    final token = ++_loadToken;
    if (deviceId == null || deviceId.isEmpty) {
      _loadedDeviceId = null;
      state = const DashboardState();
      return;
    }

    final switched = _loadedDeviceId != deviceId;
    _loadedDeviceId = deviceId;
    state = state.copyWith(
      clearDevice: switched,
      clearPing: switched,
      clearSnippet: switched,
      isLoading: true,
      clearError: true,
    );

    try {
      final fetched = await _deviceRepo.getDevice(deviceId);
      if (!mounted || token != _loadToken || _loadedDeviceId != deviceId) {
        return;
      }
      state = state.copyWith(
        device: fetched,
        localVolume: fetched.volume,
        isLoading: false,
        clearError: true,
      );
      _ref.read(devicesControllerProvider.notifier).upsertLocalDevice(fetched);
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

  void pingRobot() {
    final deviceId = _loadedDeviceId;
    if (deviceId == null) return;
    HapticFeedback.lightImpact();

    final sent = _ref.read(robotWsProvider.notifier).sendFrame({
      'type': 'ping_device',
      'ping_id': 'p-${DateTime.now().millisecondsSinceEpoch}',
    });
    if (!sent) {
      state = state.copyWith(isPinging: false, clearPing: true);
      return;
    }

    state = state.copyWith(isPinging: true);
    _pingTimeout?.cancel();
    _pingTimeout = Timer(const Duration(seconds: 5), () {
      if (mounted && state.isPinging) {
        state = state.copyWith(isPinging: false);
      }
    });
  }

  Future<void> _sendControlCommand({
    required String commandType,
    Map<String, dynamic> payload = const {},
  }) async {
    final deviceId = _loadedDeviceId;
    if (deviceId == null) return;

    state = state.copyWith(
      commandDelivery: CommandDeliveryState.sending,
      lastCommandType: commandType,
    );

    final isRobotOnline = state.device?.isOnline ?? false;
    final wsSent = isRobotOnline &&
        _ref.read(robotWsProvider.notifier).sendFrame({
          'type': commandType,
          'payload': payload,
        });

    if (wsSent) {
      state = state.copyWith(commandDelivery: CommandDeliveryState.sent);
      return;
    }

    // REST fallback (also used when robot is Offline so command queues as `pending`)
    try {
      final cmd = await _cmdRepo.dispatchCommand(
        deviceId,
        commandType: commandType,
        payload: payload,
      );
      if (!mounted || _loadedDeviceId != deviceId) return;
      final delivery = switch (cmd.status) {
        CommandStatuses.ack => CommandDeliveryState.ack,
        CommandStatuses.sent => CommandDeliveryState.sent,
        CommandStatuses.failed => CommandDeliveryState.failed,
        _ => CommandDeliveryState.pending,
      };
      state = state.copyWith(
        commandDelivery: delivery,
        lastCommandType: commandType,
      );
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(
        commandDelivery: CommandDeliveryState.failed,
        lastCommandType: commandType,
      );
      rethrow;
    }
  }

  Future<void> setEyes({
    required String mood,
    required bool curiosity,
  }) async {
    HapticFeedback.lightImpact();
    final current = state.device;
    if (current != null) {
      final optimistic = current.copyWith(
        currentMood: mood,
        curiosity: curiosity,
      );
      state = state.copyWith(device: optimistic);
      _ref
          .read(devicesControllerProvider.notifier)
          .upsertLocalDevice(optimistic);
    }
    await _sendControlCommand(
      commandType: CommandTypes.setEyes,
      payload: {'mood': mood, 'curiosity': curiosity},
    );
  }

  Future<void> playBuzzer({
    required int freq,
    required int durationMs,
    required String pattern,
  }) async {
    HapticFeedback.mediumImpact();
    await _sendControlCommand(
      commandType: CommandTypes.playBuzzer,
      payload: {
        'freq': freq.clamp(200, 4000),
        'duration_ms': durationMs.clamp(50, 1000),
        'pattern': pattern,
      },
    );
  }

  Future<void> quickSpeak(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    HapticFeedback.lightImpact();
    await _sendControlCommand(
      commandType: CommandTypes.speakText,
      payload: {
        'text': trimmed,
        if (state.device?.ttsVoice != null) 'voice': state.device!.ttsVoice,
      },
    );
  }

  Future<void> syncConfig() async {
    HapticFeedback.lightImpact();
    await _sendControlCommand(commandType: CommandTypes.syncConfig);
  }

  Future<void> rebootRobot() async {
    HapticFeedback.mediumImpact();
    await _sendControlCommand(commandType: CommandTypes.reboot);
  }

  void setVolumeDebounced(int volume) {
    final clamped = volume.clamp(0, 100);
    final deviceId = _loadedDeviceId;
    state = state.copyWith(localVolume: clamped);
    if (deviceId == null) return;

    _volumeDebounce?.cancel();
    _volumeDebounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final updated = await _deviceRepo.updateDevice(
          deviceId,
          RobotDeviceUpdateInput(volume: clamped),
        );
        if (!mounted || _loadedDeviceId != deviceId) return;
        state = state.copyWith(device: updated, localVolume: updated.volume);
        _ref.read(devicesControllerProvider.notifier).upsertLocalDevice(updated);
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _volumeDebounce?.cancel();
    _pingTimeout?.cancel();
    super.dispose();
  }
}

final dashboardControllerProvider =
    StateNotifierProvider<DashboardController, DashboardState>((ref) {
  final controller = DashboardController(ref);
  ref.listen<String?>(
    appPreferencesProvider.select((s) => s.activeDeviceId),
    (_, nextId) => controller.loadDevice(nextId),
    fireImmediately: true,
  );
  return controller;
});
