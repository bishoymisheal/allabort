import 'package:allabort_app/app/theme/app_theme.dart';
import 'package:allabort_app/core/storage/app_preferences.dart';
import 'package:allabort_app/data/api/device_repository.dart';
import 'package:allabort_app/data/api/telemetry_repository.dart';
import 'package:allabort_app/data/models/robot_command.dart';
import 'package:allabort_app/data/models/robot_device.dart';
import 'package:allabort_app/features/dashboard/pages/dashboard_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../commands_events/commands_events_test.dart';
import '../devices/devices_test.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'DashboardPage dispatches set_eyes, play_buzzer, and confirms reboot',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'allabort_active_device_id': 'robo-01',
    });
    final prefs = await SharedPreferences.getInstance();
    final deviceRepo = FakeDeviceRepository(
      initialDevices: const [
        RobotDevice(
          deviceId: 'robo-01',
          name: 'Allabort Desk',
          currentMood: 'DEFAULT',
          curiosity: false,
          volume: 80,
          isOnline: false,
        ),
      ],
    );
    final cmdRepo = FakeCommandsRepository(<RobotCommand>[]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          deviceRepositoryProvider.overrideWithValue(deviceRepo),
          commandsRepositoryProvider.overrideWithValue(cmdRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: DashboardPage(
            onOpenSettings: () {},
            onOpenDevicesFleet: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Robot cockpit'), findsOneWidget);
    expect(find.textContaining('128 × 64 OLED'), findsOneWidget);

    // 1. Tap HAPPY mood card -> queues set_eyes
    await tester.tap(find.byKey(const Key('cockpit_mood_HAPPY')));
    await tester.pumpAndSettle();
    expect(cmdRepo.commands.first.commandType, CommandTypes.setEyes);
    expect(cmdRepo.commands.first.payload['mood'], 'HAPPY');

    final listScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;

    // 2. Tap Happy chime buzzer preset -> queues play_buzzer
    final happyBuzzer = find.byKey(const Key('buzzer_happy'));
    await tester.scrollUntilVisible(
      happyBuzzer,
      300,
      scrollable: listScrollable,
    );
    await tester.tap(happyBuzzer);
    await tester.pumpAndSettle();
    expect(cmdRepo.commands.first.commandType, CommandTypes.playBuzzer);
    expect(cmdRepo.commands.first.payload['freq'], 1318);

    // 3. Reboot requires confirmation dialog
    final rebootBtn = find.byKey(const Key('cockpit_reboot_button'));
    await tester.scrollUntilVisible(
      rebootBtn,
      300,
      scrollable: listScrollable,
    );
    await tester.tap(rebootBtn);
    await tester.pumpAndSettle();
    expect(
      cmdRepo.commands.where((c) => c.commandType == CommandTypes.reboot),
      isEmpty,
    );

    await tester.tap(find.byKey(const Key('confirm_reboot_button')));
    await tester.pumpAndSettle();
    expect(
      cmdRepo.commands.where((c) => c.commandType == CommandTypes.reboot).length,
      1,
    );
  });
}
