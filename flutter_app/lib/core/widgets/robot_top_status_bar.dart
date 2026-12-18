import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/l10n/app_strings.dart';
import '../../data/models/robot_device.dart';
import '../../data/ws/robot_ws_service.dart';
import '../../features/dashboard/controllers/dashboard_controller.dart';
import '../../features/devices/controllers/devices_controller.dart';
import '../storage/app_preferences.dart';
import '../theme/app_tokens.dart';

/// Persistent top connection bar matching ALLABORT_UIUX_Blueprint_AR_v1.pdf:
/// `robo-01 ▼` | `● Online` | `WS Live` | `Settings`
class RobotTopStatusBar extends ConsumerWidget {
  const RobotTopStatusBar({
    super.key,
    this.onOpenSettings,
    this.onOpenDevicesFleet,
    this.showBackButton = false,
    this.onBack,
  });

  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenDevicesFleet;
  final bool showBackButton;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final devicesState = ref.watch(devicesControllerProvider);
    final wsState = ref.watch(robotWsProvider);
    final pingMs = ref.watch(
      dashboardControllerProvider.select((s) => s.lastPingMs),
    );

    final activeId = prefs.activeDeviceId;
    RobotDevice? activeDevice;
    if (activeId != null) {
      for (final d in devicesState.devices) {
        if (d.deviceId == activeId) {
          activeDevice = d;
          break;
        }
      }
    }
    final isOnline = activeDevice?.isOnline ?? false;

    final (wsLabel, wsColor) = switch (wsState.status) {
      WsConnectionStatus.connected => (s.wsLive, colors.accentPrimary),
      WsConnectionStatus.connecting ||
      WsConnectionStatus.reconnecting =>
        (s.wsReconnecting, AppColors.warning),
      WsConnectionStatus.disconnected => (s.wsOffline, colors.textMuted),
    };

    return Row(
      children: [
        if (showBackButton) ...[
          IconButton(
            tooltip: s.devices,
            onPressed: onBack,
            style: IconButton.styleFrom(
              backgroundColor: colors.bgSurface,
              minimumSize: const Size(42, 42),
              side: BorderSide(color: colors.borderSubtle),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
            ),
            icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                PopupMenuButton<String>(
                  color: colors.bgElevated,
                  onSelected: (val) async {
                    if (val == '__fleet__') {
                      onOpenDevicesFleet?.call();
                      return;
                    }
                    for (final d in devicesState.devices) {
                      if (d.deviceId == val) {
                        await ref
                            .read(devicesControllerProvider.notifier)
                            .selectDevice(d);
                        break;
                      }
                    }
                  },
                  itemBuilder: (_) => [
                    for (final d in devicesState.devices)
                      PopupMenuItem<String>(
                        value: d.deviceId,
                        child: Row(
                          children: [
                            Icon(
                              Icons.circle,
                              size: 8,
                              color: d.isOnline
                                  ? AppColors.online
                                  : colors.textMuted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${d.name} (${d.deviceId})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (onOpenDevicesFleet != null) ...[
                      const PopupMenuDivider(),
                      PopupMenuItem<String>(
                        value: '__fleet__',
                        child: Row(
                          children: [
                            Icon(
                              Icons.devices_rounded,
                              size: 16,
                              color: colors.accentPrimary,
                            ),
                            const SizedBox(width: 8),
                            Text(s.switchOrManageRobots),
                          ],
                        ),
                      ),
                    ],
                  ],
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: colors.bgSurface,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            activeId ?? s.noActiveDeviceTitle,
                            style: AppTypography.monoBadge(
                              context,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_drop_down_rounded,
                          size: 16,
                          color: colors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
                if (activeId != null) ...[
                  const SizedBox(width: 6),
                  _StatusChip(
                    label: isOnline ? s.online : s.offline,
                    color: isOnline ? AppColors.online : colors.offline,
                    showDot: true,
                    filledDot: isOnline,
                  ),
                  const SizedBox(width: 6),
                  _StatusChip(
                    label: wsLabel,
                    color: wsColor,
                  ),
                  if (pingMs != null) ...[
                    const SizedBox(width: 6),
                    _StatusChip(
                      label: '$pingMs ms',
                      color: colors.accentSecondary,
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        if (onOpenSettings != null) ...[
          const SizedBox(width: AppSpacing.xs),
          InkWell(
            onTap: onOpenSettings,
            borderRadius: BorderRadius.circular(AppRadii.pill),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: colors.bgSurface,
                borderRadius: BorderRadius.circular(AppRadii.pill),
                border: Border.all(color: colors.borderSubtle),
              ),
              child: Text(
                s.settings,
                style: AppTypography.caption(context, color: colors.textPrimary)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.color,
    this.showDot = false,
    this.filledDot = true,
  });

  final String label;
  final Color color;
  final bool showDot;
  final bool filledDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: filledDot ? color : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 1.4),
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: AppTypography.caption(context, color: color)
                .copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
