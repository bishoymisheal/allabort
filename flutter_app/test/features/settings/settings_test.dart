import 'package:allabort_app/app/theme/app_theme.dart';
import 'package:allabort_app/core/storage/app_preferences.dart';
import 'package:allabort_app/data/api/device_repository.dart';
import 'package:allabort_app/data/models/robot_device.dart';
import 'package:allabort_app/features/settings/pages/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../devices/devices_test.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'SettingsPage masks API token by default, toggles binary WAV URL, and persists preferences',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'allabort_active_device_id': 'robo-01',
      'allabort_base_url': 'http://192.168.1.50:8000',
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = FakeDeviceRepository(
      initialDevices: const [
        RobotDevice(
          deviceId: 'robo-01',
          name: 'Allabort Desk',
          apiToken: 'super-secret-token-xyz',
          ttsVoice: 'ar-EG-SalmaNeural',
          volume: 80,
          currentMood: 'HAPPY',
          curiosity: false,
          isOnline: true,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          deviceRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SettingsPage(onBackToDevices: () {}),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Token must be hidden by default
    expect(find.textContaining('super-secret-token-xyz'), findsNothing);

    final listScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;

    // Scroll to ESP32 firmware section and reveal token
    final revealBtn = find.byKey(const Key('esp32_reveal_token_button'));
    await tester.scrollUntilVisible(
      revealBtn,
      300,
      scrollable: listScrollable,
    );
    await tester.tap(revealBtn);
    await tester.pumpAndSettle();

    expect(find.text('super-secret-token-xyz'), findsOneWidget);

    // Toggle Binary WAV mode
    final binaryChip = find.byKey(const Key('esp32_binary_chip'));
    await tester.scrollUntilVisible(
      binaryChip,
      200,
      scrollable: listScrollable,
    );
    await tester.tap(binaryChip);
    await tester.pumpAndSettle();
    expect(find.textContaining('audio_mode=binary'), findsOneWidget);

    // Persist Light theme preference
    final lightChip = find.byKey(const Key('theme_chip_light'));
    await tester.scrollUntilVisible(
      lightChip,
      250,
      scrollable: listScrollable,
    );
    await tester.tap(lightChip);
    await tester.pumpAndSettle();

    final savePrefsBtn = find.byKey(const Key('save_preferences_button'));
    await tester.scrollUntilVisible(
      savePrefsBtn,
      250,
      scrollable: listScrollable,
    );
    await tester.tap(savePrefsBtn);
    await tester.pumpAndSettle();

    expect(prefs.getString('allabort_theme_mode'), 'light');
  });
}
