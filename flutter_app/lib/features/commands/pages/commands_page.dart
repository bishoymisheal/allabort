import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/l10n/app_strings.dart';
import '../../../core/storage/app_preferences.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/robot_top_status_bar.dart';
import '../../../data/models/robot_command.dart';
import '../controllers/commands_controller.dart';
import '../widgets/command_timeline_card.dart';

/// Page 4 — Command Queue & History (`CommandsPage`, FE4).
class CommandsPage extends ConsumerWidget {
  const CommandsPage({
    super.key,
    required this.onOpenSettings,
    required this.onOpenDevicesFleet,
  });

  final VoidCallback onOpenSettings;
  final VoidCallback onOpenDevicesFleet;

  Future<void> _handleRetry(
    BuildContext context,
    WidgetRef ref,
    RobotCommand cmd,
  ) async {
    final s = AppStrings.of(context);
    final colors = context.allabortColors;

    if (cmd.commandType == CommandTypes.reboot) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: colors.bgSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.card),
            side: BorderSide(color: colors.borderSubtle),
          ),
          title: Text(
            s.confirmRebootRetryTitle,
            style: AppTypography.sectionHeader(ctx),
          ),
          content: Text(
            s.confirmRebootRetryBody,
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
              child: Text(s.resendRetry),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    try {
      await ref.read(commandsControllerProvider.notifier).dispatchCommand(
            commandType: cmd.commandType,
            payload: cmd.payload,
          );
      HapticFeedback.lightImpact();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.commandRetriedToast)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _handleDelete(
    BuildContext context,
    WidgetRef ref,
    RobotCommand cmd,
  ) async {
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
        title: Text(
          s.deleteCommandTitle,
          style: AppTypography.sectionHeader(ctx),
        ),
        content: Text(
          s.deleteCommandBody,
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

    if (confirmed != true) return;
    try {
      await ref.read(commandsControllerProvider.notifier).deleteCommand(cmd.id);
      HapticFeedback.mediumImpact();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _handleDebugOverride(
    BuildContext context,
    WidgetRef ref,
    RobotCommand cmd,
    String newStatus,
  ) async {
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
        title: Text(
          newStatus == CommandStatuses.ack ? s.debugMarkAck : s.debugMarkFailed,
          style: AppTypography.sectionHeader(ctx),
        ),
        content: Text(
          s.debugOverrideWarning,
          style: AppTypography.body(ctx, color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            key: const Key('confirm_debug_override_button'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.save),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await ref
          .read(commandsControllerProvider.notifier)
          .debugOverrideStatus(cmd.id, newStatus);
      HapticFeedback.lightImpact();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _dispatchSafeTestCommand(
    BuildContext context,
    WidgetRef ref,
    String preset,
  ) async {
    try {
      switch (preset) {
        case 'eyes_happy':
          await ref.read(commandsControllerProvider.notifier).dispatchCommand(
            commandType: CommandTypes.setEyes,
            payload: const {'mood': 'HAPPY', 'curiosity': true},
          );
          break;
        case 'buzzer_chime':
          await ref.read(commandsControllerProvider.notifier).dispatchCommand(
            commandType: CommandTypes.playBuzzer,
            payload: const {
              'pattern': 'happy',
              'freq': 1318,
              'duration_ms': 140,
            },
          );
          break;
        case 'sync_config':
          await ref.read(commandsControllerProvider.notifier).dispatchCommand(
                commandType: CommandTypes.syncConfig,
              );
          break;
      }
      HapticFeedback.lightImpact();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final state = ref.watch(commandsControllerProvider);
    final visible = state.visibleCommands;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: colors.accentPrimary,
          backgroundColor: colors.bgSurface,
          onRefresh: () => ref
              .read(commandsControllerProvider.notifier)
              .loadForDevice(prefs.activeDeviceId, preserveFilters: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.xxl,
            ),
            children: [
              RobotTopStatusBar(
                onOpenSettings: onOpenSettings,
                onOpenDevicesFleet: onOpenDevicesFleet,
              ),
              const SizedBox(height: AppSpacing.md),

              // Header + safe quick-test menu
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.commandsTitle,
                          style: AppTypography.displayTitle(context),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.commandsSubtitle,
                          style: AppTypography.caption(context),
                        ),
                      ],
                    ),
                  ),
                  if (prefs.activeDeviceId != null)
                    PopupMenuButton<String>(
                      color: colors.bgElevated,
                      enabled: !state.isDispatching,
                      onSelected: (p) =>
                          _dispatchSafeTestCommand(context, ref, p),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'eyes_happy',
                          child: Text('set_eyes (HAPPY)'),
                        ),
                        PopupMenuItem(
                          value: 'buzzer_chime',
                          child: Text('play_buzzer (1318 Hz)'),
                        ),
                        PopupMenuItem(
                          value: 'sync_config',
                          child: Text('sync_config'),
                        ),
                      ],
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: colors.accentPrimary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadii.control),
                          border: Border.all(
                            color: colors.accentPrimary.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.bolt_rounded,
                              size: 16,
                              color: colors.accentPrimary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              s.sendTestCommand,
                              style: AppTypography.caption(
                                context,
                                color: colors.accentPrimary,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Status filter strip (All, pending, sent, ack, failed)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _StatusFilterChip(
                      key: const Key('cmd_status_all'),
                      label: s.all,
                      selected: state.statusFilter == null,
                      accentColor: colors.accentPrimary,
                      onTap: () => ref
                          .read(commandsControllerProvider.notifier)
                          .setStatusFilter(null),
                    ),
                    for (final st in CommandStatuses.all) ...[
                      const SizedBox(width: 6),
                      _StatusFilterChip(
                        key: Key('cmd_status_$st'),
                        label: st,
                        selected: state.statusFilter == st,
                        accentColor: CommandTimelineCard.statusColor(st, colors),
                        onTap: () => ref
                            .read(commandsControllerProvider.notifier)
                            .setStatusFilter(st),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              // Command type dropdown
              DropdownButtonFormField<String>(
                key: const Key('cmd_type_dropdown'),
                initialValue: state.typeFilter ?? '__all__',
                isExpanded: true,
                dropdownColor: colors.bgElevated,
                items: [
                  DropdownMenuItem(
                    value: '__all__',
                    child: Text(
                      '${s.commandTypeFilterLabel}: ${s.all}',
                      style: AppTypography.body(context),
                    ),
                  ),
                  for (final ct in CommandTypes.all)
                    DropdownMenuItem(
                      value: ct,
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(ct, style: AppTypography.monoBody(context)),
                      ),
                    ),
                ],
                onChanged: (val) {
                  ref
                      .read(commandsControllerProvider.notifier)
                      .setTypeFilter(val == '__all__' ? null : val);
                },
              ),
              const SizedBox(height: AppSpacing.md),

              if (prefs.activeDeviceId == null)
                _CommandsPlaceholder(
                  icon: Icons.smart_toy_outlined,
                  title: s.noActiveDeviceTitle,
                  body: s.noActiveDeviceBody,
                  actionLabel: s.openDevicesList,
                  onAction: onOpenDevicesFleet,
                )
              else if (state.isLoading && state.commands.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                  child: Center(
                    child:
                        CircularProgressIndicator(color: colors.accentPrimary),
                  ),
                )
              else if (state.errorMessage != null && state.commands.isEmpty)
                _CommandsPlaceholder(
                  icon: Icons.cloud_off_rounded,
                  iconColor: colors.offline,
                  title: s.serverUnreachable,
                  body: state.errorMessage!,
                  actionLabel: s.retry,
                  onAction: () => ref
                      .read(commandsControllerProvider.notifier)
                      .loadForDevice(
                        prefs.activeDeviceId,
                        preserveFilters: true,
                      ),
                )
              else if (visible.isEmpty)
                _CommandsPlaceholder(
                  icon: Icons.playlist_add_check_rounded,
                  title: s.noCommandsTitle,
                  body: s.noCommandsBody,
                )
              else ...[
                for (final cmd in visible) ...[
                  CommandTimelineCard(
                    key: ValueKey('cmd_${cmd.id}'),
                    command: cmd,
                    onRetry: () => _handleRetry(context, ref, cmd),
                    onDelete: () => _handleDelete(context, ref, cmd),
                    onDebugOverride: (st) =>
                        _handleDebugOverride(context, ref, cmd, st),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (state.hasMore)
                  OutlinedButton(
                    onPressed: state.isLoadingMore
                        ? null
                        : () => ref
                            .read(commandsControllerProvider.notifier)
                            .loadMore(),
                    child: state.isLoadingMore
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(s.loadMore),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusFilterChip extends StatelessWidget {
  const _StatusFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? accentColor.withValues(alpha: 0.16)
              : colors.bgSurface,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(
            color: selected ? accentColor : colors.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.caption(
            context,
            color: selected ? accentColor : colors.textSecondary,
          ).copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _CommandsPlaceholder extends StatelessWidget {
  const _CommandsPlaceholder({
    required this.icon,
    required this.title,
    required this.body,
    this.iconColor,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        children: [
          Icon(icon, size: 38, color: iconColor ?? colors.textMuted),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            style: AppTypography.cardTitle(context),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: AppTypography.caption(context),
            textAlign: TextAlign.center,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
