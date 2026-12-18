import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/app_preferences.dart';
import '../../../data/api/api_client.dart';
import '../../../data/api/device_repository.dart';
import '../../../data/models/robot_device.dart';
import '../../../data/ws/robot_ws_service.dart';
import '../../devices/controllers/devices_controller.dart';

@immutable
class SettingsState {
  const SettingsState({
    this.device,
    this.isLoading = false,
    this.isSaving = false,
    this.isTestingVoice = false,
    this.errorMessage,
  });

  final RobotDevice? device;
  final bool isLoading;
  final bool isSaving;
  final bool isTestingVoice;
  final String? errorMessage;

  SettingsState copyWith({
    RobotDevice? device,
    bool clearDevice = false,
    bool? isLoading,
    bool? isSaving,
    bool? isTestingVoice,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SettingsState(
      device: clearDevice ? null : (device ?? this.device),
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      isTestingVoice: isTestingVoice ?? this.isTestingVoice,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class SettingsController extends StateNotifier<SettingsState> {
  SettingsController(this._ref) : super(const SettingsState()) {
    _wsSub = _ref.read(robotWsProvider.notifier).events.listen(_handleWsEvent);
  }

  final Ref _ref;
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  int _loadToken = 0;
  String? _loadedDeviceId;

  DeviceRepository get _repo => _ref.read(deviceRepositoryProvider);

  void _handleWsEvent(Map<String, dynamic> frame) {
    if (!mounted) return;
    if (frame['type'] == 'device_status' && state.device != null) {
      final frameId = frame['device_id']?.toString();
      if (frameId == state.device!.deviceId) {
        final merged = state.device!.mergeDeviceStatus(frame);
        state = state.copyWith(device: merged);
      }
    }
  }

  /// Loads `GET /api/v1/devices/<device_id>/`, clearing stale state on device change
  /// and ignoring any late response belonging to a previously selected device.
  Future<void> loadDevice(String? deviceId) async {
    final token = ++_loadToken;
    if (deviceId == null || deviceId.isEmpty) {
      _loadedDeviceId = null;
      state = const SettingsState();
      return;
    }

    final switched = _loadedDeviceId != deviceId;
    _loadedDeviceId = deviceId;
    state = state.copyWith(
      clearDevice: switched,
      isLoading: true,
      clearError: true,
    );

    try {
      final fetched = await _repo.getDevice(deviceId);
      if (!mounted || token != _loadToken || _loadedDeviceId != deviceId) {
        return; // Ignore late response for old device
      }
      state = state.copyWith(
        device: fetched,
        isLoading: false,
        clearError: true,
      );
      _ref.read(devicesControllerProvider.notifier).upsertLocalDevice(fetched);
    } on ApiException catch (e) {
      if (!mounted || token != _loadToken || _loadedDeviceId != deviceId) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
    } catch (e) {
      if (!mounted || token != _loadToken || _loadedDeviceId != deviceId) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<RobotDevice?> saveDeviceSettings({
    required String deviceId,
    required String name,
    required String systemPrompt,
    required String ttsVoice,
    required int volume,
    required String currentMood,
    required bool curiosity,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final updated = await _repo.updateDevice(
        deviceId,
        RobotDeviceUpdateInput(
          name: name,
          systemPrompt: systemPrompt,
          ttsVoice: ttsVoice,
          volume: volume,
          currentMood: currentMood,
          curiosity: curiosity,
        ),
      );
      if (!mounted) return null;
      if (_loadedDeviceId == deviceId) {
        state = state.copyWith(
          device: updated,
          isSaving: false,
          clearError: true,
        );
      } else {
        state = state.copyWith(isSaving: false);
      }
      _ref.read(devicesControllerProvider.notifier).upsertLocalDevice(updated);
      return updated;
    } on ApiException catch (e) {
      if (!mounted) return null;
      state = state.copyWith(isSaving: false, errorMessage: e.message);
      rethrow;
    } catch (e) {
      if (!mounted) return null;
      state = state.copyWith(isSaving: false, errorMessage: e.toString());
      rethrow;
    }
  }

  Future<void> testVoice({
    required String deviceId,
    required String sampleText,
  }) async {
    state = state.copyWith(isTestingVoice: true);
    try {
      await _repo.dispatchSpeakText(deviceId, sampleText);
    } finally {
      if (mounted) {
        state = state.copyWith(isTestingVoice: false);
      }
    }
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    super.dispose();
  }
}

final settingsControllerProvider =
    StateNotifierProvider<SettingsController, SettingsState>((ref) {
  final controller = SettingsController(ref);

  // React to active device changes automatically
  ref.listen<String?>(
    appPreferencesProvider.select((s) => s.activeDeviceId),
    (_, nextId) => controller.loadDevice(nextId),
    fireImmediately: true,
  );

  return controller;
});
