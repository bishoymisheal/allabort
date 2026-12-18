import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/app_preferences.dart';
import '../../../data/api/api_client.dart';
import '../../../data/api/device_repository.dart';
import '../../../data/models/health_status.dart';
import '../../../data/models/robot_device.dart';
import '../../../data/ws/robot_ws_service.dart';

@immutable
class DevicesState {
  const DevicesState({
    this.devices = const [],
    this.totalCount = 0,
    this.currentPage = 1,
    this.hasMore = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.isNetworkError = false,
    this.healthStatus,
    this.isCheckingHealth = false,
    this.healthError,
  });

  final List<RobotDevice> devices;
  final int totalCount;
  final int currentPage;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;
  final bool isNetworkError;
  final HealthStatus? healthStatus;
  final bool isCheckingHealth;
  final String? healthError;

  DevicesState copyWith({
    List<RobotDevice>? devices,
    int? totalCount,
    int? currentPage,
    bool? hasMore,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
    bool? isNetworkError,
    HealthStatus? healthStatus,
    bool clearHealth = false,
    bool? isCheckingHealth,
    String? healthError,
    bool clearHealthError = false,
  }) {
    return DevicesState(
      devices: devices ?? this.devices,
      totalCount: totalCount ?? this.totalCount,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isNetworkError: isNetworkError ?? this.isNetworkError,
      healthStatus: clearHealth ? null : (healthStatus ?? this.healthStatus),
      isCheckingHealth: isCheckingHealth ?? this.isCheckingHealth,
      healthError:
          clearHealthError ? null : (healthError ?? this.healthError),
    );
  }
}

class DevicesController extends StateNotifier<DevicesState> {
  DevicesController(this._ref) : super(const DevicesState()) {
    _wsSub = _ref.read(robotWsProvider.notifier).events.listen(_handleWsEvent);
  }

  final Ref _ref;
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  int _loadGeneration = 0;

  DeviceRepository get _repo => _ref.read(deviceRepositoryProvider);

  /// Upserts a list of devices by stable `device_id` to prevent REST/WS duplicates.
  static List<RobotDevice> upsertDevices(
    List<RobotDevice> current,
    List<RobotDevice> incoming, {
    bool replaceAll = false,
  }) {
    final map = <String, RobotDevice>{};
    if (!replaceAll) {
      for (final d in current) {
        map[d.deviceId] = d;
      }
    }
    for (final d in incoming) {
      map[d.deviceId] = d;
    }
    final list = map.values.toList()
      ..sort((a, b) => a.deviceId.compareTo(b.deviceId));
    return list;
  }

  void _handleWsEvent(Map<String, dynamic> frame) {
    if (!mounted) return;
    final type = frame['type'];
    if (type == '_ws_reconnected') {
      initialize();
      return;
    }
    if (type == 'device_status') {
      final deviceId = frame['device_id']?.toString();
      if (deviceId == null || deviceId.isEmpty) return;
      final idx = state.devices.indexWhere((d) => d.deviceId == deviceId);
      if (idx >= 0) {
        final updated = state.devices[idx].mergeDeviceStatus(frame);
        final next = List<RobotDevice>.from(state.devices)..[idx] = updated;
        state = state.copyWith(devices: next);
      }
    } else if (type == 'robot_state') {
      final activeId = _ref.read(appPreferencesProvider).activeDeviceId;
      if (activeId == null) return;
      final idx = state.devices.indexWhere((d) => d.deviceId == activeId);
      if (idx >= 0) {
        final d = state.devices[idx];
        final updated = d.copyWith(
          currentMood:
              frame['mood']?.toString().toUpperCase() ?? d.currentMood,
          curiosity: frame['curiosity'] is bool
              ? frame['curiosity'] as bool
              : d.curiosity,
        );
        final next = List<RobotDevice>.from(state.devices)..[idx] = updated;
        state = state.copyWith(devices: next);
      }
    }
  }

  Future<void> initialize() async {
    final activeId = _ref.read(appPreferencesProvider).activeDeviceId;
    if (activeId != null && activeId.isNotEmpty) {
      _ref.read(robotWsProvider.notifier).connect(activeId);
    }
    await Future.wait([
      checkHealth(),
      refreshDevices(),
    ]);
  }

  Future<void> checkHealth() async {
    state = state.copyWith(isCheckingHealth: true, clearHealthError: true);
    try {
      final health = await _repo.checkHealth();
      if (!mounted) return;
      state = state.copyWith(
        healthStatus: health,
        isCheckingHealth: false,
        clearHealthError: true,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        clearHealth: true,
        isCheckingHealth: false,
        healthError: e.message,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        clearHealth: true,
        isCheckingHealth: false,
        healthError: e.toString(),
      );
    }
  }

  Future<void> refreshDevices() async {
    final gen = ++_loadGeneration;
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      isNetworkError: false,
    );
    try {
      final page = await _repo.listDevices(page: 1, pageSize: 20);
      if (!mounted || gen != _loadGeneration) return;
      state = state.copyWith(
        devices: upsertDevices(const [], page.results, replaceAll: true),
        totalCount: page.count,
        currentPage: 1,
        hasMore: page.hasMore,
        isLoading: false,
        clearError: true,
        isNetworkError: false,
      );
    } on ApiException catch (e) {
      if (!mounted || gen != _loadGeneration) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
        isNetworkError: e.isNetworkError,
      );
    } catch (e) {
      if (!mounted || gen != _loadGeneration) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
        isNetworkError: false,
      );
    }
  }

  Future<void> loadMoreDevices() async {
    if (state.isLoadingMore || !state.hasMore) return;
    final nextPage = state.currentPage + 1;
    final gen = _loadGeneration;
    state = state.copyWith(isLoadingMore: true);
    try {
      final page = await _repo.listDevices(page: nextPage, pageSize: 20);
      if (!mounted || gen != _loadGeneration) return;
      state = state.copyWith(
        devices: upsertDevices(state.devices, page.results),
        totalCount: page.count,
        currentPage: nextPage,
        hasMore: page.hasMore,
        isLoadingMore: false,
      );
    } catch (_) {
      if (!mounted || gen != _loadGeneration) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<RobotDevice> registerDevice(RobotDeviceCreateInput input) async {
    final created = await _repo.createDevice(input);
    if (mounted) {
      state = state.copyWith(
        devices: upsertDevices(state.devices, [created]),
        totalCount: state.totalCount + 1,
      );
    }
    return created;
  }

  Future<void> deleteDevice(String deviceId) async {
    await _repo.deleteDevice(deviceId);
    if (!mounted) return;
    final updated =
        state.devices.where((d) => d.deviceId != deviceId).toList();
    state = state.copyWith(
      devices: updated,
      totalCount: (state.totalCount - 1).clamp(0, 999999),
    );

    final activeId = _ref.read(appPreferencesProvider).activeDeviceId;
    if (activeId == deviceId) {
      await _ref.read(appPreferencesProvider.notifier).setActiveDeviceId(null);
      _ref.read(robotWsProvider.notifier).disconnect();
    }
  }

  Future<void> selectDevice(RobotDevice device) async {
    await _ref
        .read(appPreferencesProvider.notifier)
        .setActiveDeviceId(device.deviceId);
    _ref.read(robotWsProvider.notifier).connect(device.deviceId);
  }

  void upsertLocalDevice(RobotDevice device) {
    state = state.copyWith(
      devices: upsertDevices(state.devices, [device]),
    );
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    super.dispose();
  }
}

final devicesControllerProvider =
    StateNotifierProvider<DevicesController, DevicesState>((ref) {
  return DevicesController(ref);
});
