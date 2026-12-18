import 'package:allabort_app/app/theme/app_theme.dart';
import 'package:allabort_app/core/storage/app_preferences.dart';
import 'package:allabort_app/data/api/device_repository.dart';
import 'package:allabort_app/data/api/telemetry_repository.dart';
import 'package:allabort_app/data/models/chat_message.dart';
import 'package:allabort_app/data/models/paginated_response.dart';
import 'package:allabort_app/data/models/robot_command.dart';
import 'package:allabort_app/data/models/robot_event.dart';
import 'package:allabort_app/features/commands/controllers/commands_controller.dart';
import 'package:allabort_app/features/commands/pages/commands_page.dart';
import 'package:allabort_app/features/events/controllers/events_controller.dart';
import 'package:allabort_app/features/events/pages/events_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../devices/devices_test.dart';

class FakeCommandsRepository implements CommandsRepository {
  FakeCommandsRepository(this.commands);

  final List<RobotCommand> commands;
  int dispatchCount = 0;

  @override
  Future<PaginatedResponse<RobotCommand>> listCommands(
    String deviceId, {
    String? status,
    String? commandType,
    int page = 1,
    int pageSize = 20,
  }) async {
    final filtered = commands.where((c) {
      if (status != null && c.status != status) return false;
      if (commandType != null && c.commandType != commandType) return false;
      return true;
    }).toList();
    return PaginatedResponse(count: filtered.length, results: filtered);
  }

  @override
  Future<RobotCommand> dispatchCommand(
    String deviceId, {
    required String commandType,
    Map<String, dynamic> payload = const {},
  }) async {
    dispatchCount++;
    final created = RobotCommand(
      id: 'cmd-retry-$dispatchCount',
      deviceId: deviceId,
      commandType: commandType,
      payload: payload,
      status: CommandStatuses.pending,
      createdAt: DateTime.now(),
    );
    commands.insert(0, created);
    return created;
  }

  @override
  Future<RobotCommand> updateCommand(
    String deviceId,
    String commandId, {
    String? status,
    Map<String, dynamic>? payload,
    Map<String, dynamic>? responseData,
  }) async {
    final idx = commands.indexWhere((c) => c.id == commandId);
    final old = commands[idx];
    final updated = RobotCommand(
      id: old.id,
      deviceId: old.deviceId,
      commandType: old.commandType,
      payload: payload ?? old.payload,
      status: status ?? old.status,
      responseData: responseData ?? old.responseData,
      createdAt: old.createdAt,
      executedAt: DateTime.now(),
    );
    commands[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteCommand(String deviceId, String commandId) async {
    commands.removeWhere((c) => c.id == commandId);
  }
}

class FakeEventsRepository implements EventsRepository {
  FakeEventsRepository(this.events);

  final List<RobotEvent> events;
  String? lastPurgedType;

  @override
  Future<PaginatedResponse<RobotEvent>> listEvents(
    String deviceId, {
    String? eventType,
    int page = 1,
    int pageSize = 20,
  }) async {
    final filtered = eventType == null
        ? List<RobotEvent>.from(events)
        : events.where((e) => e.eventType == eventType).toList();
    return PaginatedResponse(count: filtered.length, results: filtered);
  }

  @override
  Future<RobotEvent> logEvent(
    String deviceId, {
    required String eventType,
    required String message,
    Map<String, dynamic> metadata = const {},
  }) async {
    final ev = RobotEvent(
      id: 'ev-${events.length + 1}',
      deviceId: deviceId,
      eventType: eventType,
      message: message,
      metadata: metadata,
      createdAt: DateTime.now(),
    );
    events.insert(0, ev);
    return ev;
  }

  @override
  Future<ClearResult> purgeEvents(
    String deviceId, {
    String? eventType,
    DateTime? before,
  }) async {
    lastPurgedType = eventType;
    final beforeCount = events.length;
    if (eventType != null) {
      events.removeWhere((e) => e.eventType == eventType);
    } else if (before != null) {
      events.removeWhere((e) => e.createdAt.isBefore(before));
    } else {
      events.clear();
    }
    return ClearResult(deleted: beforeCount - events.length);
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('Commands & Events upsert deduplicates by UUID', () {
    final now = DateTime.now();
    final c1 = RobotCommand(
      id: 'cmd-1',
      deviceId: 'robo-01',
      commandType: 'set_eyes',
      status: 'pending',
      createdAt: now,
    );
    final c1Ack = RobotCommand(
      id: 'cmd-1',
      deviceId: 'robo-01',
      commandType: 'set_eyes',
      status: 'ack',
      createdAt: now,
    );
    final mergedCmds = CommandsController.upsertCommands([c1], [c1Ack]);
    expect(mergedCmds.length, 1);
    expect(mergedCmds.single.status, 'ack');

    final e1 = RobotEvent(
      id: 'ev-1',
      deviceId: 'robo-01',
      eventType: 'connected',
      message: 'Connected',
      createdAt: now,
    );
    final mergedEvents = EventsController.upsertEvents([e1], [e1]);
    expect(mergedEvents.length, 1);
  });

  testWidgets('CommandsPage filters timeline, expands details, and retries command',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'allabort_active_device_id': 'robo-01',
    });
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final cmdRepo = FakeCommandsRepository([
      RobotCommand(
        id: '7d8f4c32-1111',
        deviceId: 'robo-01',
        commandType: 'set_eyes',
        payload: const {'mood': 'HAPPY', 'curiosity': true},
        status: 'ack',
        responseData: const {'ok': true},
        createdAt: now,
        executedAt: now.add(const Duration(milliseconds: 120)),
      ),
      RobotCommand(
        id: '36ad9999-2222',
        deviceId: 'robo-01',
        commandType: 'play_buzzer',
        payload: const {'freq': 1200, 'duration_ms': 180},
        status: 'pending',
        createdAt: now.subtract(const Duration(seconds: 10)),
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          deviceRepositoryProvider.overrideWithValue(FakeDeviceRepository()),
          commandsRepositoryProvider.overrideWithValue(cmdRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: CommandsPage(
            onOpenSettings: () {},
            onOpenDevicesFleet: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('set_eyes'), findsOneWidget);
    expect(find.text('play_buzzer'), findsOneWidget);

    // Filter by 'ack'
    await tester.tap(find.byKey(const Key('cmd_status_ack')));
    await tester.pumpAndSettle();
    expect(find.text('set_eyes'), findsOneWidget);
    expect(find.text('play_buzzer'), findsNothing);

    // Reset filter to All, expand card, and tap Retry
    await tester.tap(find.byKey(const Key('cmd_status_all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('command_card_7d8f4c32-1111')));
    await tester.pumpAndSettle();

    expect(find.text('Payload'), findsOneWidget);
    await tester.tap(find.byKey(const Key('retry_cmd_7d8f4c32-1111')));
    await tester.pumpAndSettle();
    expect(cmdRepo.dispatchCount, 1);
  });

  testWidgets(
      'EventsPage distinguishes DEBUG diagnostic records and executes scoped purge',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'allabort_active_device_id': 'robo-01',
    });
    final prefs = await SharedPreferences.getInstance();
    final eventsRepo = FakeEventsRepository([
      RobotEvent(
        id: 'ev-hw-1',
        deviceId: 'robo-01',
        eventType: 'connected',
        message: 'Robot connected via WS',
        createdAt: DateTime.now(),
      ),
      RobotEvent(
        id: 'ev-err-1',
        deviceId: 'robo-01',
        eventType: 'error',
        message: 'Audio stream interrupted',
        createdAt: DateTime.now().subtract(const Duration(seconds: 5)),
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          deviceRepositoryProvider.overrideWithValue(FakeDeviceRepository()),
          eventsRepositoryProvider.overrideWithValue(eventsRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: EventsPage(
            onOpenSettings: () {},
            onOpenDevicesFleet: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Robot connected via WS'), findsOneWidget);
    expect(find.text('DEBUG'), findsNothing);

    // Log a diagnostic event -> must carry DEBUG badge
    await tester.tap(find.byKey(const Key('open_log_event_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('log_event_message_field')),
      'QA mic check',
    );
    await tester.tap(find.byKey(const Key('submit_log_event_button')));
    await tester.pumpAndSettle();

    expect(find.text('QA mic check'), findsOneWidget);
    expect(find.text('DEBUG'), findsOneWidget);

    // Scoped purge of 'error' events only
    await tester.tap(find.byKey(const Key('open_purge_logs_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('purge_review_confirm_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm_purge_dialog_button')));
    await tester.pumpAndSettle();

    expect(eventsRepo.lastPurgedType, 'error');
    expect(find.text('Audio stream interrupted'), findsNothing);
    expect(find.text('Robot connected via WS'), findsOneWidget);
  });
}
