import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../app/l10n/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/json_viewer_box.dart';
import '../../../data/models/robot_command.dart';

/// Expandable Command Timeline Card matching Blueprint Page 07.
class CommandTimelineCard extends StatefulWidget {
  const CommandTimelineCard({
    super.key,
    required this.command,
    required this.onRetry,
    required this.onDelete,
    required this.onDebugOverride,
  });

  final RobotCommand command;
  final VoidCallback onRetry;
  final VoidCallback onDelete;
  final ValueChanged<String> onDebugOverride;

  static Color statusColor(String status, AllabortColors colors) {
    switch (status.toLowerCase()) {
      case CommandStatuses.ack:
        return AppColors.online;
      case CommandStatuses.sent:
        return colors.accentPrimary;
      case CommandStatuses.failed:
        return colors.offline;
      default:
        return AppColors.warning;
    }
  }

  static IconData iconForType(String type) {
    switch (type) {
      case CommandTypes.setEyes:
        return Icons.visibility_rounded;
      case CommandTypes.playBuzzer:
        return Icons.music_note_rounded;
      case CommandTypes.speakText:
        return Icons.record_voice_over_rounded;
      case CommandTypes.syncConfig:
        return Icons.sync_rounded;
      case CommandTypes.reboot:
        return Icons.restart_alt_rounded;
      default:
        return Icons.terminal_rounded;
    }
  }

  @override
  State<CommandTimelineCard> createState() => _CommandTimelineCardState();
}

class _CommandTimelineCardState extends State<CommandTimelineCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final cmd = widget.command;
    final badgeColor = CommandTimelineCard.statusColor(cmd.status, colors);
    final createdTime = DateFormat('HH:mm:ss').format(cmd.createdAt.toLocal());
    final executedTime = cmd.executedAt != null
        ? DateFormat('HH:mm:ss.SSS').format(cmd.executedAt!.toLocal())
        : '—';
    final deltaMs = cmd.executionDeltaMs;
    final isDebugAck = cmd.responseData is Map &&
        (cmd.responseData as Map)['debug_override'] == true;

    return Container(
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(
          color: _expanded
              ? colors.accentPrimary.withValues(alpha: 0.45)
              : colors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: Key('command_card_${cmd.id}'),
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _expanded = !_expanded);
            },
            borderRadius: BorderRadius.circular(AppRadii.card),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        CommandTimelineCard.iconForType(cmd.commandType),
                        size: 18,
                        color: colors.accentPrimary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            cmd.commandType,
                            style: AppTypography.monoBody(context)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      if (isDebugAck) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          margin: const EdgeInsetsDirectional.only(end: 6),
                          decoration: BoxDecoration(
                            color: AppColors.curiosity.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                            border: Border.all(
                              color: AppColors.curiosity.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            s.debugBadge,
                            style: AppTypography.monoBadge(
                              context,
                              color: AppColors.curiosity,
                            ),
                          ),
                        ),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          border: Border.all(
                            color: badgeColor.withValues(alpha: 0.38),
                          ),
                        ),
                        child: Text(
                          s.commandStatusLabel(cmd.status),
                          style: AppTypography.monoBadge(
                            context,
                            color: badgeColor,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: [
                        Text(
                          '${cmd.shortId} · $createdTime',
                          style: AppTypography.monoBadge(context),
                        ),
                        if (deltaMs != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            '· $deltaMs ms',
                            style: AppTypography.monoBadge(
                              context,
                              color: colors.accentSecondary,
                            ),
                          ),
                        ],
                        const Spacer(),
                        Icon(
                          _expanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 18,
                          color: colors.textMuted,
                        ),
                      ],
                    ),
                  ),
                  if (cmd.payloadSummary.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      cmd.payloadSummary,
                      style: AppTypography.caption(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Expanded Details Accordion
          if (_expanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DetailRow(label: 'UUID', value: cmd.id),
                  const SizedBox(height: 4),
                  _DetailRow(label: s.createdLabel, value: createdTime),
                  const SizedBox(height: 4),
                  _DetailRow(label: s.executedLabel, value: executedTime),
                  if (deltaMs != null) ...[
                    const SizedBox(height: 4),
                    _DetailRow(
                      label: s.executionDeltaLabel,
                      value: '$deltaMs ms',
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(s.payloadLabel, style: AppTypography.cardTitle(context)),
                  const SizedBox(height: 6),
                  JsonViewerBox(data: cmd.payload),
                  const SizedBox(height: 12),
                  Text(s.responseLabel, style: AppTypography.cardTitle(context)),
                  const SizedBox(height: 6),
                  JsonViewerBox(
                    data: cmd.responseData,
                    emptyText: 'null',
                  ),
                  const SizedBox(height: 14),
                  Text(s.actionsLabel, style: AppTypography.cardTitle(context)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: Key('retry_cmd_${cmd.id}'),
                          onPressed: widget.onRetry,
                          style: OutlinedButton.styleFrom(
                            backgroundColor: colors.bgElevated,
                          ),
                          icon: Icon(
                            Icons.replay_rounded,
                            size: 17,
                            color: colors.accentPrimary,
                          ),
                          label: Text(s.resendRetry),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: Key('delete_cmd_${cmd.id}'),
                          onPressed: widget.onDelete,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: colors.offline,
                            side: BorderSide(
                              color: colors.offline.withValues(alpha: 0.45),
                            ),
                            backgroundColor:
                                colors.offline.withValues(alpha: 0.10),
                          ),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 17,
                          ),
                          label: Text(s.delete),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  PopupMenuButton<String>(
                    color: colors.bgElevated,
                    onSelected: widget.onDebugOverride,
                    itemBuilder: (_) => [
                      PopupMenuItem<String>(
                        value: CommandStatuses.ack,
                        child: Text(s.debugMarkAck),
                      ),
                      PopupMenuItem<String>(
                        value: CommandStatuses.failed,
                        child: Text(s.debugMarkFailed),
                      ),
                    ],
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: colors.bgElevated,
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        border: Border.all(color: colors.borderSubtle),
                      ),
                      child: Text(
                        s.debugOverrideLabel,
                        style: AppTypography.caption(
                          context,
                          color: colors.textSecondary,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: AppTypography.caption(context)),
        ),
        Flexible(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              value,
              style: AppTypography.monoBadge(
                context,
                color: context.allabortColors.textPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }
}
