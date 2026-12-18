import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/app_preferences.dart';
import '../features/devices/pages/devices_page.dart';
import '../features/settings/pages/settings_page.dart';
import 'theme/app_theme.dart';

/// Root ALLABORT Flutter application (FE1 scope: Devices & Pairing + Settings).
/// Designed so FE3 can seamlessly mount `DevicesPage` and `SettingsPage` into the
/// shared shell / router once the foundation branch is merged.
class AllabortApp extends ConsumerStatefulWidget {
  const AllabortApp({super.key});

  @override
  ConsumerState<AllabortApp> createState() => _AllabortAppState();
}

class _AllabortAppState extends ConsumerState<AllabortApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  void _openSettings() {
    _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (ctx) => SettingsPage(
          onBackToDevices: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final isArabic = prefs.localeCode == 'ar';

    return MaterialApp(
      title: isArabic ? 'اللابورت' : 'ALLABORT',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      themeMode: prefs.themeMode,
      theme: AppTheme.light(isArabic: isArabic),
      darkTheme: AppTheme.dark(isArabic: isArabic),
      locale: prefs.locale,
      supportedLocales: const [
        Locale('en'),
        Locale('ar'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: DevicesPage(
        onOpenSettings: _openSettings,
        onDeviceSelected: (_) => _openSettings(),
      ),
    );
  }
}
