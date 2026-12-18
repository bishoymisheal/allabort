import 'package:allabort_app/app/theme/app_theme.dart';
import 'package:allabort_app/core/storage/app_preferences.dart';
import 'package:allabort_app/data/api/device_repository.dart';
import 'package:allabort_app/data/models/health_status.dart';
import 'package:allabort_app/data/models/paginated_response.dart';
import 'package:allabort_app/data/models/robot_device.dart';
import 'package:allabort_app/features/devices/controllers/devices_controller.dart';
import 'package:allabort_app/features/devices/pages/devices_page.dart';
import 'package:allabort_app/features/devices/widgets/register_robot_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeDeviceRepository implements DeviceRepository {
  FakeDeviceRepository({List<RobotDevice>? initialDevices})
      : devices = List<RobotDevice>.from(initialDevices ?? const []);

  final List<RobotDevice> devices;
  final List<String> deletedIds = [];

  @override
  Future<HealthStatus> checkHealth() async {
    return HealthStatus(
      status: 'ok',
      database: 'connected',
      channelLayer: 'RedisChannelLayer',
      timestamp: DateTime.now(),
    );
  }

  @override
  Future<PaginatedResponse<RobotDevice>> listDevices({
    int page = 1,
    int pageSize = 20,
  }) async {
    return PaginatedResponse(
      count: devices.length,
      results: List<RobotDevice>.from(devices),
    );
  }

  @override
  Future<RobotDevice> createDevice(RobotDeviceCreateInput input) async {
    final created = RobotDevice(
      deviceId: input.deviceId,
      name: input.name,
      ttsVoice: input.ttsVoice,
      volume: input.volume,
      systemPrompt: input.systemPrompt,
      apiToken: input.apiToken ?? 'generated-token-123',
      currentMood: input.currentMood,
      curiosity: input.curiosity,
    );
    devices.add(created);
    return created;
  }

  @override
  Future<RobotDevice> getDevice(String deviceId) async {
    return devices.firstWhere((d) => d.deviceId == deviceId);
  }

  @override
  Future<RobotDevice> updateDevice(
    String deviceId,
    RobotDeviceUpdateInput input,
  ) async {
    final idx = devices.indexWhere((d) => d.deviceId == deviceId);
    final updated = devices[idx].copyWith(
      name: input.name,
      systemPrompt: input.systemPrompt,
      ttsVoice: input.ttsVoice,
      volume: input.volume,
      currentMood: input.currentMood,
      curiosity: input.curiosity,
    );
    devices[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteDevice(String deviceId) async {
    deletedIds.add(deviceId);
    devices.removeWhere((d) => d.deviceId == deviceId);
  }

  @override
  Future<Map<String, dynamic>> dispatchSpeakText(
    String deviceId,
    String text, {
    String? voice,
  }) async {
    return {'status': 'pending', 'command_type': 'speak_text'};
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('deviceIdSlugRegex validates slugs strictly', () {
    expect(deviceIdSlugRegex.hasMatch('robo-01'), isTrue);
    expect(deviceIdSlugRegex.hasMatch('Lab_Bot_99'), isTrue);
    expect(deviceIdSlugRegex.hasMatch('robo 01'), isFalse);
    expect(deviceIdSlugRegex.hasMatch('robo/01'), isFalse);
    expect(deviceIdSlugRegex.hasMatch(''), isFalse);
  });

  test('DevicesController.upsertDevices deduplicates by device_id', () {
    final d1 = const RobotDevice(deviceId: 'robo-01', name: 'Old Name');
    final d1Updated = const RobotDevice(deviceId: 'robo-01', name: 'New Name');
    final d2 = const RobotDevice(deviceId: 'robo-02', name: 'Lab Bot');

    final merged = DevicesController.upsertDevices([d1], [d1Updated, d2]);
    expect(merged.length, 2);
    expect(merged.first.deviceId, 'robo-01');
    expect(merged.first.name, 'New Name');
  });

  testWidgets('DevicesPage shows health status, devices, and registers new robot',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = FakeDeviceRepository(
      initialDevices: [
        RobotDevice(
          deviceId: 'robo-01',
          name: 'Allabort Desk',
          isOnline: true,
          currentMood: 'HAPPY',
          volume: 80,
          lastSeen: DateTime.now(),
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
          home: DevicesPage(
            onOpenSettings: () {},
            onDeviceSelected: (_) {},
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Healthy'), findsOneWidget);
    expect(find.text('Allabort Desk'), findsOneWidget);
    expect(find.text('robo-01'), findsOneWidget);

    // Open Register Robot sheet
    await tester.tap(find.byKey(const Key('add_robot_button')));
    await tester.pumpAndSettle();

    // Test invalid slug validation
    await tester.enterText(
      find.byKey(const Key('register_device_id_field')),
      'bad id!',
    );
    await tester.enterText(
      find.byKey(const Key('register_device_name_field')),
      'Study Buddy',
    );
    final submitBtn = find.byKey(const Key('register_submit_button'));
    await tester.ensureVisible(submitBtn);
    await tester.pumpAndSettle();
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();
    expect(repo.devices.length, 1);

    // Enter valid slug and submit
    final idField = find.byKey(const Key('register_device_id_field'));
    await tester.ensureVisible(idField);
    await tester.enterText(idField, 'robo-03');
    await tester.ensureVisible(submitBtn);
    await tester.pumpAndSettle();
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(repo.devices.length, 2);
    expect(find.text('Study Buddy'), findsOneWidget);
  });
}
