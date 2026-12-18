import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/app_preferences.dart';
import '../core/theme/app_tokens.dart';
import '../features/chat/pages/chat_page.dart';
import '../features/commands/pages/commands_page.dart';
import '../features/devices/pages/devices_page.dart';
import '../features/events/pages/events_page.dart';
import '../features/settings/pages/settings_page.dart';
import 'l10n/app_strings.dart';
import 'theme/app_theme.dart';

/// Root ALLABORT Flutter application integrating:
/// - FE1: Devices & Pairing (`lib/features/devices/`) + Settings (`lib/features/settings/`)
/// - FE2: AI Voice Chat & Audio (`lib/features/chat/`)
/// - FE4: Commands Queue (`lib/features/commands/`) + Events Telemetry (`lib/features/events/`)
class AllabortApp extends ConsumerStatefulWidget {
  const AllabortApp({super.key});

  @override
  ConsumerState<AllabortApp> createState() => _AllabortAppState();
}

class _AllabortAppState extends ConsumerState<AllabortApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  int _selectedTabIndex = 0;

  void _openSettings() {
    _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (ctx) => SettingsPage(
          onBackToDevices: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  void _switchToTab(int index) {
    setState(() => _selectedTabIndex = index);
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
      home: _MainShell(
        currentIndex: _selectedTabIndex,
        onTabChanged: _switchToTab,
        onOpenSettings: _openSettings,
      ),
    );
  }
}

class _MainShell extends StatelessWidget {
  const _MainShell({
    required this.currentIndex,
    required this.onTabChanged,
    required this.onOpenSettings,
  });

  final int currentIndex;
  final ValueChanged<int> onTabChanged;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);

    final pages = <Widget>[
      DevicesPage(
        onOpenSettings: onOpenSettings,
        onDeviceSelected: (_) => onTabChanged(1),
      ),
      ChatPage(
        onOpenSettings: onOpenSettings,
        onOpenDevicesFleet: () => onTabChanged(0),
      ),
      CommandsPage(
        onOpenSettings: onOpenSettings,
        onOpenDevicesFleet: () => onTabChanged(0),
      ),
      EventsPage(
        onOpenSettings: onOpenSettings,
        onOpenDevicesFleet: () => onTabChanged(0),
      ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: currentIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: colors.bgSurface,
          border: Border(top: BorderSide(color: colors.borderSubtle)),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: colors.bgSurface,
            indicatorColor: colors.accentPrimary.withValues(alpha: 0.16),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return AppTypography.caption(
                context,
                color: selected ? colors.accentPrimary : colors.textSecondary,
              ).copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              );
            }),
            iconTheme: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return IconThemeData(
                color: selected ? colors.accentPrimary : colors.textSecondary,
                size: 22,
              );
            }),
          ),
          child: NavigationBar(
            height: 64,
            elevation: 0,
            selectedIndex: currentIndex,
            onDestinationSelected: onTabChanged,
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.devices_rounded),
                label: s.navDevices,
              ),
              NavigationDestination(
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                selectedIcon: const Icon(Icons.chat_bubble_rounded),
                label: s.navChat,
              ),
              NavigationDestination(
                icon: const Icon(Icons.receipt_long_rounded),
                label: s.navCommands,
              ),
              NavigationDestination(
                icon: const Icon(Icons.sensors_rounded),
                label: s.navEvents,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
