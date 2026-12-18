import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/l10n/app_strings.dart';
import '../../../core/storage/app_preferences.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../data/models/robot_device.dart';
import '../controllers/devices_controller.dart';
import '../widgets/device_card.dart';
import '../widgets/register_robot_sheet.dart';
import '../widgets/server_connection_card.dart';

/// Page 1 — Device Fleet & Pairing (`DevicesPage`).
class DevicesPage extends ConsumerStatefulWidget {
  const DevicesPage({
    super.key,
    required this.onOpenSettings,
    required this.onDeviceSelected,
  });

  final VoidCallback onOpenSettings;
  final ValueChanged<RobotDevice> onDeviceSelected;

  @override
  ConsumerState<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends ConsumerState<DevicesPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(devicesControllerProvider.notifier).initialize();
      }
    });
  }

  Future<void> _openRegisterSheet() async {
    HapticFeedback.lightImpact();
    final s = AppStrings.of(context);
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RegisterRobotSheet(
        onSubmit: (input) async {
          await ref
              .read(devicesControllerProvider.notifier)
              .registerDevice(input);
        },
      ),
    );

    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.robotRegistered)),
      );
    }
  }

  Future<void> _confirmAndDelete(RobotDevice device) async {
    final s = AppStrings.of(context);
    final colors = context.allabortColors;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(color: colors.borderSubtle),
        ),
        title: Text(s.deleteDeviceTitle, style: AppTypography.sectionHeader(ctx)),
        content: Text(
          s.deleteDeviceBody(device.name, device.deviceId),
          style: AppTypography.body(ctx, color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: colors.offline),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.delete),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await ref
          .read(devicesControllerProvider.notifier)
          .deleteDevice(device.deviceId);
      HapticFeedback.mediumImpact();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.deviceDeleted(device.deviceId))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final state = ref.watch(devicesControllerProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                color: colors.accentPrimary,
                backgroundColor: colors.bgSurface,
                onRefresh: () =>
                    ref.read(devicesControllerProvider.notifier).initialize(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.lg,
                  ),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    // Header with ALLABORT Logo + Settings shortcut
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset(
                            'assets/images/allabort_logo.jpg',
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              width: 44,
                              height: 44,
                              color: colors.bgSurface,
                              child: Icon(
                                Icons.smart_toy_rounded,
                                color: colors.accentPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.yourRobots,
                                style: AppTypography.displayTitle(context),
                              ),
                              Text(
                                s.manageAndConnect,
                                style: AppTypography.caption(context),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: s.settings,
                          onPressed: widget.onOpenSettings,
                          style: IconButton.styleFrom(
                            backgroundColor: colors.bgSurface,
                            minimumSize: const Size(48, 48),
                            side: BorderSide(color: colors.borderSubtle),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppRadii.control),
                            ),
                          ),
                          icon: Icon(
                            Icons.settings_rounded,
                            color: colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Server Connection Card
                    ServerConnectionCard(
                      baseUrl: prefs.normalizedBaseUrl,
                      healthStatus: state.healthStatus,
                      isChecking: state.isCheckingHealth,
                      healthError: state.healthError,
                      onTestConnection: () => ref
                          .read(devicesControllerProvider.notifier)
                          .checkHealth(),
                      onEditUrl: (newUrl) async {
                        await ref
                            .read(appPreferencesProvider.notifier)
                            .setBaseUrl(newUrl);
                        await ref
                            .read(devicesControllerProvider.notifier)
                            .initialize();
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Section header
                    Row(
                      children: [
                        Text(
                          s.registeredRobots,
                          style: AppTypography.cardTitle(context),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        if (state.totalCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.bgElevated,
                              borderRadius: BorderRadius.circular(AppRadii.pill),
                              border: Border.all(color: colors.borderSubtle),
                            ),
                            child: Text(
                              '${state.totalCount}',
                              style: AppTypography.monoBadge(context),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Content states: Loading / Error / Empty / List
                    if (state.isLoading && state.devices.isEmpty)
                      _LoadingState()
                    else if (state.errorMessage != null && state.devices.isEmpty)
                      _ErrorState(
                        title: state.isNetworkError
                            ? s.serverUnreachable
                            : s.failedToLoadDevices,
                        message: state.errorMessage!,
                        onRetry: () => ref
                            .read(devicesControllerProvider.notifier)
                            .initialize(),
                      )
                    else if (state.devices.isEmpty)
                      _EmptyState(onAdd: _openRegisterSheet)
                    else ...[
                      for (final device in state.devices) ...[
                        DeviceCard(
                          device: device,
                          isActive: prefs.activeDeviceId == device.deviceId,
                          onTap: () async {
                            await ref
                                .read(devicesControllerProvider.notifier)
                                .selectDevice(device);
                            widget.onDeviceSelected(device);
                          },
                          onDelete: () => _confirmAndDelete(device),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      if (state.hasMore)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: OutlinedButton(
                            onPressed: state.isLoadingMore
                                ? null
                                : () => ref
                                    .read(devicesControllerProvider.notifier)
                                    .loadMoreDevices(),
                            child: state.isLoadingMore
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(s.loadMore),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),

            // Bottom Primary "+ Add robot" button matching Page 01 blueprint
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: ElevatedButton(
                key: const Key('add_robot_button'),
                onPressed: _openRegisterSheet,
                child: Text(s.addRobot),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
      child: Center(
        child: CircularProgressIndicator(color: colors.accentPrimary),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        children: [
          Icon(Icons.smart_toy_outlined, size: 42, color: colors.textMuted),
          const SizedBox(height: AppSpacing.sm),
          Text(
            s.noRobotsTitle,
            style: AppTypography.cardTitle(context),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            s.noRobotsBody,
            style: AppTypography.caption(context),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.offline.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          Icon(Icons.cloud_off_rounded, size: 36, color: colors.offline),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            style: AppTypography.cardTitle(context),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: AppTypography.caption(context),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(s.retry),
          ),
        ],
      ),
    );
  }
}
