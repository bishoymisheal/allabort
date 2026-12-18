import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' show Bidi, DateFormat;

import '../../../app/l10n/app_strings.dart';
import '../../../core/storage/app_preferences.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/oled_eye_widget.dart';
import '../../../data/models/chat_message.dart';
import '../controllers/chat_audio_controller.dart';

/// Deterministic waveform heights mimicking Blueprint Page 06 audio bars.
const List<double> _kWaveformBars = [
  0.30, 0.55, 0.40, 0.85, 0.50, 0.95, 0.35, 0.70, 0.60, 1.00, 0.45, 0.80,
  0.35, 0.90, 0.55, 0.75, 0.40, 0.95, 0.60, 0.45, 0.80, 0.50, 0.65, 0.35,
];

/// Renders `user`, `robot`, and `flutter_tts` bubbles matching Blueprint Page 06.
/// Independently detects RTL/LTR text direction per message using `Bidi.detectRtlDirectionality`.
class ChatMessageBubble extends ConsumerWidget {
  const ChatMessageBubble({
    super.key,
    required this.message,
  });

  final ChatMessage message;

  static bool isRtlText(String text) => Bidi.detectRtlDirectionality(text);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (message.isUser) {
      return _buildUserBubble(context);
    }
    if (message.isRemoteTts) {
      return _buildRemoteTtsBubble(context, ref);
    }
    return _buildRobotBubble(context, ref);
  }

  Widget _buildUserBubble(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final timeStr = DateFormat('HH:mm').format(message.createdAt.toLocal());

    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.84,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: colors.accentPrimary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(
              color: colors.accentPrimary.withValues(alpha: 0.38),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _BidiMessageText(text: message.text),
              const SizedBox(height: 6),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  '$timeStr · ${s.youLabel}',
                  style: AppTypography.caption(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRobotBubble(BuildContext context, WidgetRef ref) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final moodColor = OledEyeWidget.colorForMood(message.mood);
    final timeStr = DateFormat('HH:mm').format(message.createdAt.toLocal());
    final metaRight = message.latencyMs != null
        ? '${message.latencyMs} ms · $timeStr'
        : timeStr;

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.bgSurface,
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: colors.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                OledEyeWidget(
                  mood: message.mood,
                  isOnline: true,
                  enableBlink: false,
                  width: 32,
                  height: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.allabortSpeakerLabel,
                    style: AppTypography.cardTitle(context),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: moodColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(
                      color: moodColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    s.moodLabel(message.mood),
                    style: AppTypography.monoBadge(context, color: moodColor)
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _BidiMessageText(text: message.text),
            if (message.audioUrl != null) ...[
              const SizedBox(height: 12),
              _EmbeddedWaveformPlayer(
                messageId: message.id,
                rawAudioUrl: message.audioUrl!,
                accentColor: colors.accentSecondary,
                trailingMeta: metaRight,
              ),
            ] else ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    metaRight,
                    style: AppTypography.monoBadge(context),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRemoteTtsBubble(BuildContext context, WidgetRef ref) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final teal = colors.accentSecondary;
    final timeStr = DateFormat('HH:mm').format(message.createdAt.toLocal());
    final metaRight = message.latencyMs != null
        ? '${message.latencyMs} ms · $timeStr'
        : timeStr;

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.bgSurface,
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: teal.withValues(alpha: 0.50), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.record_voice_over_rounded, size: 16, color: teal),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    s.remoteTtsLabel,
                    style: AppTypography.cardTitle(context, color: teal),
                  ),
                ),
                if (message.audioUrl == null)
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      metaRight,
                      style: AppTypography.monoBadge(context),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _BidiMessageText(text: message.text),
            if (message.audioUrl != null) ...[
              const SizedBox(height: 12),
              _EmbeddedWaveformPlayer(
                messageId: message.id,
                rawAudioUrl: message.audioUrl!,
                accentColor: teal,
                trailingMeta: metaRight,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BidiMessageText extends StatelessWidget {
  const _BidiMessageText({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final rtl = ChatMessageBubble.isRtlText(text);
    final style = rtl
        ? GoogleFonts.cairo(
            fontSize: 14.5,
            height: 1.5,
            color: colors.textPrimary,
          )
        : GoogleFonts.inter(
            fontSize: 14,
            height: 1.5,
            color: colors.textPrimary,
          );

    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Align(
        alignment: rtl ? Alignment.centerRight : Alignment.centerLeft,
        child: Text(
          text,
          textAlign: rtl ? TextAlign.right : TextAlign.left,
          style: style,
        ),
      ),
    );
  }
}

class _EmbeddedWaveformPlayer extends ConsumerWidget {
  const _EmbeddedWaveformPlayer({
    required this.messageId,
    required this.rawAudioUrl,
    required this.accentColor,
    required this.trailingMeta,
  });

  final String messageId;
  final String rawAudioUrl;
  final Color accentColor;
  final String trailingMeta;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.allabortColors;
    final prefs = ref.watch(appPreferencesProvider);
    final audioState = ref.watch(chatAudioControllerProvider);

    final isActive = audioState.activeMessageId == messageId;
    final isPlaying = isActive && audioState.isPlaying;
    final isBuffering = isActive && audioState.isBuffering;
    final progress = audioState.progressFor(messageId);
    final resolvedUrl = prefs.resolveMediaUrl(rawAudioUrl);

    final displayDur = isActive && audioState.duration > Duration.zero
        ? _formatDuration(
            isPlaying ? audioState.position : audioState.duration,
          )
        : '0:03';

    return Column(
      children: [
        Row(
          children: [
            InkWell(
              key: Key('play_audio_$messageId'),
              onTap: () {
                HapticFeedback.lightImpact();
                ref.read(chatAudioControllerProvider.notifier).togglePlay(
                      messageId: messageId,
                      resolvedUrl: resolvedUrl,
                    );
              },
              borderRadius: BorderRadius.circular(AppRadii.pill),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.bgElevated,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isPlaying ? accentColor : colors.borderSubtle,
                  ),
                ),
                alignment: Alignment.center,
                child: isBuffering
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: accentColor,
                        ),
                      )
                    : Icon(
                        isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 22,
                        color: isPlaying ? accentColor : colors.textPrimary,
                      ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: LayoutBuilder(
                builder: (ctx, constraints) {
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) {
                      if (!isActive || constraints.maxWidth <= 0) return;
                      final ratio =
                          details.localPosition.dx / constraints.maxWidth;
                      ref
                          .read(chatAudioControllerProvider.notifier)
                          .seekRatio(messageId, ratio);
                    },
                    child: SizedBox(
                      height: 30,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: List.generate(_kWaveformBars.length, (i) {
                          final barRatio = i / _kWaveformBars.length;
                          final lit = isActive &&
                              (isPlaying ? barRatio <= progress : false);
                          final barColor = lit
                              ? accentColor
                              : accentColor.withValues(
                                  alpha: isActive ? 0.45 : 0.65,
                                );
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 120),
                            width: 3,
                            height: (26 * _kWaveformBars[i]).clamp(5.0, 26.0),
                            decoration: BoxDecoration(
                              color: barColor,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          );
                        }),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(displayDur, style: AppTypography.monoBadge(context)),
              Text(trailingMeta, style: AppTypography.monoBadge(context)),
            ],
          ),
        ),
      ],
    );
  }

  static String _formatDuration(Duration d) {
    final mins = d.inMinutes;
    final secs = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}
