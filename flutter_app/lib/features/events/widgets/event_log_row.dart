import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../app/l10n/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/json_viewer_box.dart';
import '../../../data/models/robot_event.dart';

/// Event Log Row matching Blueprint Page 08 with left color accent bar,
/// exact `HH:mm:ss.SSS` timestamp, DEBUG badge distinction, and expandable metadata JSON.
class EventLogRow extends StatefulWidget {
  const EventLogRow({
    super.key,
    required this.event,
  });

  final RobotEvent event;

  static Color colorForType(String type, AllabortColors colors) {
    switch (type) {
      case RobotEventTypes.connected:
      case RobotEventTypes.commandAck:
        return AppColors.online;
      case RobotEventTypes.disconnected:
      case RobotEventTypes.error:
        return colors.offline;
      case RobotEventTypes.listening:
        return AppColors.stateListening;
      case RobotEventTypes.thinking:
        return AppColors.stateThinking;
      case RobotEventTypes.speaking:
        return AppColors.stateSpeaking;
      case RobotEventTypes.buttonPressed:
        return AppColors.warning;
      default:
        return colors.accentPrimary;
    }
  }

  static IconData iconForType(String type) {
    switch (type) {
      case RobotEventTypes.connected:
        return Icons.wifi_rounded;
      case RobotEventTypes.disconnected:
        return Icons.wifi_off_rounded;
      case RobotEventTypes.buttonPressed:
        return Icons.radio_button_checked_rounded;
      case RobotEventTypes.listening:
        return Icons.mic_rounded;
      case RobotEventTypes.thinking:
        return Icons.psychology_rounded;
      case RobotEventTypes.speaking:
        return Icons.graphic_eq_rounded;
      case RobotEventTypes.commandAck:
        return Icons.check_circle_outline_rounded;
      case RobotEventTypes.error:
        return Icons.error_outline_rounded;
      default:
        return Icons.sensors_rounded;
    }
  }

  @override
  State<EventLogRow> createState() => _EventLogRowState();
}

class _EventLogRowState extends State<EventLogRow> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final ev = widget.event;
    final accent = EventLogRow.colorForType(ev.eventType, colors);
    final timeStr = DateFormat('HH:mm:ss.SSS').format(ev.createdAt.toLocal());

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(
          color: ev.eventType == RobotEventTypes.error
              ? colors.offline.withValues(alpha: 0.45)
              : colors.borderSubtle,
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: accent),
            Expanded(
              child: InkWell(
                key: Key('event_row_${ev.id}'),
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _expanded = !_expanded);
                },
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            EventLogRow.iconForType(ev.eventType),
                            size: 16,
                            color: accent,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                ev.eventType,
                                style: AppTypography.monoBody(
                                  context,
                                  color: ev.eventType == RobotEventTypes.error
                                      ? colors.offline
                                      : colors.textPrimary,
                                ).copyWith(fontWeight: FontWeight.w700),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          if (ev.isDebugEvent) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              margin: const EdgeInsetsDirectional.only(end: 6),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.curiosity.withValues(alpha: 0.16),
                                borderRadius:
                                    BorderRadius.circular(AppRadii.pill),
                                border: Border.all(
                                  color: AppColors.curiosity
                                      .withValues(alpha: 0.45),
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
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              timeStr,
                              style: AppTypography.monoBadge(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ev.message,
                        style: AppTypography.body(
                          context,
                          color: colors.textSecondary,
                        ),
                      ),
                      if (_expanded) ...[
                        const SizedBox(height: 10),
                        JsonViewerBox(data: ev.metadata),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
