import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/app_preferences.dart';
import '../core/theme/app_tokens.dart';
import '../data/ws/robot_ws_service.dart';
import '../features/chat/pages/chat_page.dart';
import '../features/commands/pages/commands_page.dart';
import '../features/dashboard/controllers/dashboard_controller.dart';
import '../features/dashboard/pages/dashboard_page.dart';
import '../features/devices/controllers/devices_controller.dart';
import '../features/devices/pages/devices_page.dart';
import '../features/events/pages/events_page.dart';
import '../features/settings/pages/settings_page.dart';
import 'l10n/app_strings.dart';
import 'theme/app_theme.dart';

/// Complete 6-page ALLABORT Flutter application matching Blueprint Page 03:
/// - App launch -> DevicesPage (if no active device) or 4-tab MainShell
/// - MainShell tabs: Cockpit (FE3) | Chat (FE2) | Commands (FE4) | Events (FE4)
/// - Pushed routes: DevicesPage (FE1 fleet switcher) & SettingsPage (FE1 settings)
/// - Observes `AppLifecycleState.resumed` to reconnect WebSocket & rehydrate state.
class AllabortApp extends ConsumerStatefulWidget {
  const AllabortApp({super.key});

  @override
  ConsumerState<AllabortApp> createState() => _AllabortAppState();
}

class _AllabortAppState extends ConsumerState<AllabortApp>
    with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  int _selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (!mounted) return;
      final activeId = ref.read(appPreferencesProvider).activeDeviceId;
      if (activeId != null && activeId.isNotEmpty) {
        ref.read(robotWsProvider.notifier).connect(activeId);
        ref.read(devicesControllerProvider.notifier).initialize();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(robotWsProvider.notifier).ensureConnected();
      final activeId = ref.read(appPreferencesProvider).activeDeviceId;
      if (activeId != null && activeId.isNotEmpty) {
        ref.read(dashboardControllerProvider.notifier).loadDevice(activeId);
      }
    }
  }

  void _openSettings() {
    _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (ctx) => SettingsPage(
          onBackToDevices: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  void _openDevicesFleet() {
    _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (ctx) => DevicesPage(
          onOpenSettings: _openSettings,
          onDeviceSelected: (_) {
            Navigator.of(ctx).pop();
            setState(() => _selectedTabIndex = 0);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final isArabic = prefs.localeCode == 'ar';
    final hasActiveDevice =
        prefs.activeDeviceId != null && prefs.activeDeviceId!.isNotEmpty;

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
      home: hasActiveDevice
          ? _MainShell(
              currentIndex: _selectedTabIndex,
              onTabChanged: (i) => setState(() => _selectedTabIndex = i),
              onOpenSettings: _openSettings,
              onOpenDevicesFleet: _openDevicesFleet,
            )
          : DevicesPage(
              onOpenSettings: _openSettings,
              onDeviceSelected: (_) => setState(() => _selectedTabIndex = 0),
            ),
    );
  }
}

class _MainShell extends StatelessWidget {
  const _MainShell({
    required this.currentIndex,
    required this.onTabChanged,
    required this.onOpenSettings,
    required this.onOpenDevicesFleet,
  });

  final int currentIndex;
  final ValueChanged<int> onTabChanged;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenDevicesFleet;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);

    final pages = <Widget>[
      DashboardPage(
        onOpenSettings: onOpenSettings,
        onOpenDevicesFleet: onOpenDevicesFleet,
      ),
      ChatPage(
        onOpenSettings: onOpenSettings,
        onOpenDevicesFleet: onOpenDevicesFleet,
      ),
      CommandsPage(
        onOpenSettings: onOpenSettings,
        onOpenDevicesFleet: onOpenDevicesFleet,
      ),
      EventsPage(
        onOpenSettings: onOpenSettings,
        onOpenDevicesFleet: onOpenDevicesFleet,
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
                icon: const Icon(Icons.dashboard_outlined),
                selectedIcon: const Icon(Icons.dashboard_rounded),
                label: s.navCockpit,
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
