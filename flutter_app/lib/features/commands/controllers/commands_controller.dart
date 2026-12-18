import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/app_preferences.dart';
import '../../../data/api/api_client.dart';
import '../../../data/api/telemetry_repository.dart';
import '../../../data/models/robot_command.dart';
import '../../../data/ws/robot_ws_service.dart';

@immutable
class CommandsState {
  const CommandsState({
    this.commands = const [],
    this.statusFilter,
    this.typeFilter,
    this.currentPage = 1,
    this.hasMore = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.isDispatching = false,
    this.errorMessage,
  });

  final List<RobotCommand> commands;
  final String? statusFilter;
  final String? typeFilter;
  final int currentPage;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;
  final bool isDispatching;
  final String? errorMessage;

  List<RobotCommand> get visibleCommands {
    return commands.where((c) {
      if (statusFilter != null && c.status != statusFilter) return false;
      if (typeFilter != null && c.commandType != typeFilter) return false;
      return true;
    }).toList();
  }

  CommandsState copyWith({
    List<RobotCommand>? commands,
    String? statusFilter,
    bool clearStatusFilter = false,
    String? typeFilter,
    bool clearTypeFilter = false,
    int? currentPage,
    bool? hasMore,
    bool? isLoading,
    bool? isLoadingMore,
    bool? isDispatching,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CommandsState(
      commands: commands ?? this.commands,
      statusFilter:
          clearStatusFilter ? null : (statusFilter ?? this.statusFilter),
      typeFilter: clearTypeFilter ? null : (typeFilter ?? this.typeFilter),
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isDispatching: isDispatching ?? this.isDispatching,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class CommandsController extends StateNotifier<CommandsState> {
  CommandsController(this._ref) : super(const CommandsState()) {
    _wsSub = _ref.read(robotWsProvider.notifier).events.listen(_handleWsEvent);
  }

  final Ref _ref;
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  int _loadToken = 0;
  String? _loadedDeviceId;

  CommandsRepository get _repo => _ref.read(commandsRepositoryProvider);

  /// Upserts commands by UUID `id`, sorted newest first (`createdAt` descending).
  static List<RobotCommand> upsertCommands(
    List<RobotCommand> current,
    List<RobotCommand> incoming, {
    bool replaceAll = false,
  }) {
    final map = <String, RobotCommand>{};
    if (!replaceAll) {
      for (final c in current) {
        if (c.id.isNotEmpty) map[c.id] = c;
      }
    }
    for (final c in incoming) {
      if (c.id.isNotEmpty) map[c.id] = c;
    }
    final list = map.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  void _handleWsEvent(Map<String, dynamic> frame) {
    if (!mounted || _loadedDeviceId == null) return;
    final type = frame['type'];
    if (type == '_ws_reconnected') {
      loadForDevice(_loadedDeviceId, preserveFilters: true);
      return;
    }
    if (type == 'command_update' && frame['command'] is Map<String, dynamic>) {
      final cmd =
          RobotCommand.fromJson(frame['command'] as Map<String, dynamic>);
      if (cmd.deviceId.isNotEmpty && cmd.deviceId != _loadedDeviceId) return;
      if (cmd.status == CommandStatuses.ack) {
        HapticFeedback.lightImpact();
      }
      state = state.copyWith(
        commands: upsertCommands(state.commands, [cmd]),
      );
    }
  }

  Future<void> loadForDevice(
    String? deviceId, {
    bool preserveFilters = false,
  }) async {
    final token = ++_loadToken;
    if (deviceId == null || deviceId.isEmpty) {
      _loadedDeviceId = null;
      state = const CommandsState();
      return;
    }

    final switched = _loadedDeviceId != deviceId;
    _loadedDeviceId = deviceId;
    final statusF = (preserveFilters || !switched) ? state.statusFilter : null;
    final typeF = (preserveFilters || !switched) ? state.typeFilter : null;

    state = CommandsState(
      commands: switched ? const [] : state.commands,
      statusFilter: statusF,
      typeFilter: typeF,
      isLoading: true,
    );

    try {
      final page = await _repo.listCommands(
        deviceId,
        status: statusF,
        commandType: typeF,
        page: 1,
        pageSize: 20,
      );
      if (!mounted || token != _loadToken || _loadedDeviceId != deviceId) {
        return;
      }
      state = state.copyWith(
        commands: upsertCommands(const [], page.results, replaceAll: true),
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

  Future<void> setStatusFilter(String? status) async {
    if (state.statusFilter == status) return;
    state = state.copyWith(
      statusFilter: status,
      clearStatusFilter: status == null,
    );
    await loadForDevice(_loadedDeviceId, preserveFilters: true);
  }

  Future<void> setTypeFilter(String? commandType) async {
    if (state.typeFilter == commandType) return;
    state = state.copyWith(
      typeFilter: commandType,
      clearTypeFilter: commandType == null,
    );
    await loadForDevice(_loadedDeviceId, preserveFilters: true);
  }

  Future<void> loadMore() async {
    final deviceId = _loadedDeviceId;
    if (deviceId == null || state.isLoadingMore || !state.hasMore) return;
    final token = _loadToken;
    final nextPage = state.currentPage + 1;
    state = state.copyWith(isLoadingMore: true);

    try {
      final page = await _repo.listCommands(
        deviceId,
        status: state.statusFilter,
        commandType: state.typeFilter,
        page: nextPage,
        pageSize: 20,
      );
      if (!mounted || token != _loadToken || _loadedDeviceId != deviceId) {
        return;
      }
      state = state.copyWith(
        commands: upsertCommands(state.commands, page.results),
        currentPage: nextPage,
        hasMore: page.hasMore,
        isLoadingMore: false,
      );
    } catch (_) {
      if (!mounted || token != _loadToken) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<RobotCommand?> dispatchCommand({
    required String commandType,
    Map<String, dynamic> payload = const {},
  }) async {
    final deviceId = _loadedDeviceId;
    if (deviceId == null) return null;
    state = state.copyWith(isDispatching: true);
    try {
      final created = await _repo.dispatchCommand(
        deviceId,
        commandType: commandType,
        payload: payload,
      );
      if (mounted && _loadedDeviceId == deviceId) {
        state = state.copyWith(
          commands: upsertCommands(state.commands, [created]),
          isDispatching: false,
        );
      }
      return created;
    } finally {
      if (mounted) state = state.copyWith(isDispatching: false);
    }
  }

  /// Manual diagnostic status override (`PATCH /commands/<id>/`), explicitly tagged in `response_data`
  /// so it is never confused with an authentic ESP32 hardware acknowledgement.
  Future<RobotCommand?> debugOverrideStatus(
    String commandId,
    String newStatus,
  ) async {
    final deviceId = _loadedDeviceId;
    if (deviceId == null) return null;
    final updated = await _repo.updateCommand(
      deviceId,
      commandId,
      status: newStatus,
      responseData: {
        'debug_override': true,
        'status': newStatus,
        'source': 'flutter_debug_ui',
      },
    );
    if (mounted && _loadedDeviceId == deviceId) {
      state = state.copyWith(
        commands: upsertCommands(state.commands, [updated]),
      );
    }
    return updated;
  }

  Future<void> deleteCommand(String commandId) async {
    final deviceId = _loadedDeviceId;
    if (deviceId == null) return;
    await _repo.deleteCommand(deviceId, commandId);
    if (mounted && _loadedDeviceId == deviceId) {
      state = state.copyWith(
        commands: state.commands.where((c) => c.id != commandId).toList(),
      );
    }
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    super.dispose();
  }
}

final commandsControllerProvider =
    StateNotifierProvider<CommandsController, CommandsState>((ref) {
  final controller = CommandsController(ref);
  ref.listen<String?>(
    appPreferencesProvider.select((s) => s.activeDeviceId),
    (_, nextId) => controller.loadForDevice(nextId),
    fireImmediately: true,
  );
  return controller;
});
