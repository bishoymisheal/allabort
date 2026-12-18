import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/app_preferences.dart';
import '../../../data/api/api_client.dart';
import '../../../data/api/telemetry_repository.dart';
import '../../../data/models/chat_message.dart';
import '../../../data/models/robot_event.dart';
import '../../../data/ws/robot_ws_service.dart';

@immutable
class EventsState {
  const EventsState({
    this.events = const [],
    this.typeFilter,
    this.liveTail = true,
    this.liveArrivalCount = 0,
    this.currentPage = 1,
    this.hasMore = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
  });

  final List<RobotEvent> events;
  final String? typeFilter;
  final bool liveTail;
  final int liveArrivalCount;
  final int currentPage;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;

  List<RobotEvent> get visibleEvents {
    if (typeFilter == null) return events;
    return events.where((e) => e.eventType == typeFilter).toList();
  }

  EventsState copyWith({
    List<RobotEvent>? events,
    String? typeFilter,
    bool clearTypeFilter = false,
    bool? liveTail,
    int? liveArrivalCount,
    int? currentPage,
    bool? hasMore,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
  }) {
    return EventsState(
      events: events ?? this.events,
      typeFilter: clearTypeFilter ? null : (typeFilter ?? this.typeFilter),
      liveTail: liveTail ?? this.liveTail,
      liveArrivalCount: liveArrivalCount ?? this.liveArrivalCount,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class EventsController extends StateNotifier<EventsState> {
  EventsController(this._ref) : super(const EventsState()) {
    _wsSub = _ref.read(robotWsProvider.notifier).events.listen(_handleWsEvent);
  }

  final Ref _ref;
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  int _loadToken = 0;
  String? _loadedDeviceId;

  EventsRepository get _repo => _ref.read(eventsRepositoryProvider);

  /// Upserts events by UUID `id`, sorted newest first (`createdAt` descending).
  static List<RobotEvent> upsertEvents(
    List<RobotEvent> current,
    List<RobotEvent> incoming, {
    bool replaceAll = false,
  }) {
    final map = <String, RobotEvent>{};
    if (!replaceAll) {
      for (final e in current) {
        if (e.id.isNotEmpty) map[e.id] = e;
      }
    }
    for (final e in incoming) {
      if (e.id.isNotEmpty) map[e.id] = e;
    }
    final list = map.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  void _handleWsEvent(Map<String, dynamic> frame) {
    if (!mounted || _loadedDeviceId == null) return;
    final type = frame['type'];
    if (type == '_ws_reconnected') {
      // Preserve displayed log while re-fetching missed events on reconnect
      loadForDevice(
        _loadedDeviceId,
        preserveFilters: true,
        keepExistingOnRefresh: true,
      );
      return;
    }
    if (type == 'robot_event' && frame['event'] is Map<String, dynamic>) {
      final ev = RobotEvent.fromJson(frame['event'] as Map<String, dynamic>);
      if (ev.deviceId.isNotEmpty && ev.deviceId != _loadedDeviceId) return;
      final alreadyExists = state.events.any((e) => e.id == ev.id);
      state = state.copyWith(
        events: upsertEvents(state.events, [ev]),
        liveArrivalCount:
            alreadyExists ? state.liveArrivalCount : state.liveArrivalCount + 1,
      );
    }
  }

  void setLiveTail(bool enabled) {
    state = state.copyWith(liveTail: enabled);
  }

  Future<void> loadForDevice(
    String? deviceId, {
    bool preserveFilters = false,
    bool keepExistingOnRefresh = false,
  }) async {
    final token = ++_loadToken;
    if (deviceId == null || deviceId.isEmpty) {
      _loadedDeviceId = null;
      state = const EventsState();
      return;
    }

    final switched = _loadedDeviceId != deviceId;
    _loadedDeviceId = deviceId;
    final filter = (preserveFilters || !switched) ? state.typeFilter : null;

    state = EventsState(
      events: (switched && !keepExistingOnRefresh) ? const [] : state.events,
      typeFilter: filter,
      liveTail: state.liveTail,
      liveArrivalCount: state.liveArrivalCount,
      isLoading: true,
    );

    try {
      final page = await _repo.listEvents(
        deviceId,
        eventType: filter,
        page: 1,
        pageSize: 20,
      );
      if (!mounted || token != _loadToken || _loadedDeviceId != deviceId) {
        return;
      }
      state = state.copyWith(
        events: upsertEvents(
          keepExistingOnRefresh ? state.events : const [],
          page.results,
          replaceAll: !keepExistingOnRefresh,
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

  Future<void> setTypeFilter(String? eventType) async {
    if (state.typeFilter == eventType) return;
    state = state.copyWith(
      typeFilter: eventType,
      clearTypeFilter: eventType == null,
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
      final page = await _repo.listEvents(
        deviceId,
        eventType: state.typeFilter,
        page: nextPage,
        pageSize: 20,
      );
      if (!mounted || token != _loadToken || _loadedDeviceId != deviceId) {
        return;
      }
      state = state.copyWith(
        events: upsertEvents(state.events, page.results),
        currentPage: nextPage,
        hasMore: page.hasMore,
        isLoadingMore: false,
      );
    } catch (_) {
      if (!mounted || token != _loadToken) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  /// Logs a manual diagnostic event (`POST /events/`) tagged with `source: debug_ui`
  /// so QA test records are clearly distinguished from physical hardware events.
  Future<RobotEvent?> logDiagnosticEvent({
    required String eventType,
    required String message,
    Map<String, dynamic> metadata = const {},
  }) async {
    final deviceId = _loadedDeviceId;
    if (deviceId == null) return null;
    final taggedMeta = <String, dynamic>{
      'source': 'debug_ui',
      ...metadata,
    };
    final created = await _repo.logEvent(
      deviceId,
      eventType: eventType,
      message: message,
      metadata: taggedMeta,
    );
    if (mounted && _loadedDeviceId == deviceId) {
      state = state.copyWith(
        events: upsertEvents(state.events, [created]),
      );
    }
    return created;
  }

  Future<ClearResult> purgeEvents({
    String? eventType,
    DateTime? before,
  }) async {
    final deviceId = _loadedDeviceId;
    if (deviceId == null) return const ClearResult(deleted: 0);
    final res = await _repo.purgeEvents(
      deviceId,
      eventType: eventType,
      before: before,
    );
    if (mounted && _loadedDeviceId == deviceId) {
      await loadForDevice(deviceId, preserveFilters: true);
    }
    return res;
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    super.dispose();
  }
}

final eventsControllerProvider =
    StateNotifierProvider<EventsController, EventsState>((ref) {
  final controller = EventsController(ref);
  ref.listen<String?>(
    appPreferencesProvider.select((s) => s.activeDeviceId),
    (_, nextId) => controller.loadForDevice(nextId),
    fireImmediately: true,
  );
  return controller;
});
