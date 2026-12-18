import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/l10n/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/oled_eye_widget.dart';
import '../../../data/models/robot_device.dart';

/// Device Card matching Page 01 of ALLABORT_UIUX_Blueprint_AR_v1.pdf.
class DeviceCard extends StatelessWidget {
  const DeviceCard({
    super.key,
    required this.device,
    required this.isActive,
    required this.onTap,
    required this.onDelete,
  });

  final RobotDevice device;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final moodColor = OledEyeWidget.colorForMood(
      device.currentMood,
      isOnline: device.isOnline,
    );

    return Dismissible(
      key: ValueKey('device_${device.deviceId}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        onDelete();
        return false; // Deletion is performed only after explicit confirmation dialog
      },
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        decoration: BoxDecoration(
          color: colors.offline.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: colors.offline.withValues(alpha: 0.4)),
        ),
        child: Icon(Icons.delete_outline_rounded, color: colors.offline),
      ),
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colors.bgSurface,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(
              color: isActive ? colors.accentPrimary : colors.borderSubtle,
              width: isActive ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  OledEyeWidget(
                    mood: device.currentMood,
                    curiosity: device.curiosity,
                    isOnline: device.isOnline,
                    width: 58,
                    height: 44,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          device.name,
                          style: AppTypography.cardTitle(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            device.deviceId,
                            style: AppTypography.monoBadge(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: s.delete,
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: colors.textSecondary,
                      size: 20,
                    ),
                    color: colors.bgElevated,
                    onSelected: (value) {
                      if (value == 'delete') onDelete();
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: colors.offline,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              s.delete,
                              style: TextStyle(color: colors.offline),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  _StatusPill(
                    label: device.isOnline ? s.online : s.offline,
                    color: device.isOnline ? AppColors.online : colors.offline,
                    filledDot: device.isOnline,
                  ),
                  const Spacer(),
                  Text(
                    _formatLastSeen(device.lastSeen, s),
                    style: AppTypography.caption(context),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  _MetaChip(
                    label: VoicePresets.shortName(device.ttsVoice),
                    isMono: true,
                  ),
                  _MetaChip(
                    label: 'Vol ${device.volume}%',
                    isMono: true,
                  ),
                  _MetaChip(
                    label: s.moodLabel(device.currentMood),
                    accentColor: moodColor,
                  ),
                  if (device.curiosity)
                    const _MetaChip(
                      label: 'Curiosity',
                      accentColor: AppColors.curiosity,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatLastSeen(DateTime? lastSeen, AppStrings s) {
    if (lastSeen == null) return s.neverSeen;
    final diff = DateTime.now().difference(lastSeen.toLocal());
    if (diff.inSeconds < 60) return s.seenJustNow;
    if (diff.inMinutes < 60) return s.seenMinutesAgo(diff.inMinutes);
    if (diff.inHours < 24) return s.seenHoursAgo(diff.inHours);
    return s.seenDaysAgo(diff.inDays);
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
    required this.filledDot,
  });

  final String label;
  final Color color;
  final bool filledDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: filledDot ? color : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 1.5),
            ),
          ),
          const SizedBox(width: 6),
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

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.label,
    this.accentColor,
    this.isMono = false,
  });

  final String label;
  final Color? accentColor;
  final bool isMono;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final fg = accentColor ?? colors.textSecondary;
    final bg = accentColor != null
        ? accentColor!.withValues(alpha: 0.12)
        : colors.bgElevated;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(
          color: accentColor != null
              ? accentColor!.withValues(alpha: 0.35)
              : colors.borderSubtle,
        ),
      ),
      child: Text(
        label,
        style: isMono
            ? AppTypography.monoBadge(context, color: fg)
            : AppTypography.caption(context, color: fg),
      ),
    );
  }
}
