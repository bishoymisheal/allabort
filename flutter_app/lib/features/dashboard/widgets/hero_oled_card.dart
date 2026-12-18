import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/l10n/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/oled_eye_widget.dart';

/// Hero 128×64 OLED Hardware Monitor Card matching Blueprint Page 05.
/// Features a matte dark bezel (`#05080E`), subtle dot-matrix canvas, live OLED eyes,
/// 60fps activity animations (`listening` / `thinking` / `speaking`), and Ping button.
class HeroOledCard extends StatefulWidget {
  const HeroOledCard({
    super.key,
    required this.mood,
    required this.curiosity,
    required this.isOnline,
    required this.pipelineState,
    required this.spokenSnippet,
    required this.lastPingMs,
    required this.isPinging,
    required this.onPing,
  });

  final String mood;
  final bool curiosity;
  final bool isOnline;
  final String pipelineState;
  final String? spokenSnippet;
  final int? lastPingMs;
  final bool isPinging;
  final VoidCallback onPing;

  @override
  State<HeroOledCard> createState() => _HeroOledCardState();
}

class _HeroOledCardState extends State<HeroOledCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _activityController;

  @override
  void initState() {
    super.initState();
    _activityController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _syncActivityAnimation();
  }

  @override
  void didUpdateWidget(covariant HeroOledCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pipelineState != widget.pipelineState) {
      _syncActivityAnimation();
    }
  }

  void _syncActivityAnimation() {
    final active = widget.pipelineState != 'idle';
    if (active && !_activityController.isAnimating) {
      _activityController.repeat();
    } else if (!active && _activityController.isAnimating) {
      _activityController.stop();
    }
  }

  @override
  void dispose() {
    _activityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final stateUpper = widget.pipelineState.toUpperCase();
    final stateColor = switch (widget.pipelineState.toLowerCase()) {
      'listening' => AppColors.stateListening,
      'thinking' => AppColors.stateThinking,
      'speaking' => AppColors.stateSpeaking,
      _ => AppColors.darkAccentSecondary,
    };
    final moodColor = OledEyeWidget.colorForMood(
      widget.mood,
      isOnline: true,
    );

    return Container(
      height: 196,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF05080E),
        borderRadius: BorderRadius.circular(AppRadii.oledCard),
        border: Border.all(
          color: moodColor.withValues(alpha: 0.30),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: moodColor.withValues(alpha: 0.12),
            blurRadius: 24,
            spreadRadius: -4,
          ),
        ],
      ),
      child: Stack(
        children: [
          // Subtle 128×64 dot-matrix grid
          Positioned.fill(
            child: CustomPaint(
              painter: _DotMatrixPainter(),
            ),
          ),

          // Top bar: State badge + Ping button
          Positioned(
            top: 12,
            left: 14,
            right: 14,
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: stateColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(
                      color: stateColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    stateUpper,
                    style: AppTypography.monoBadge(context, color: stateColor)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const Spacer(),
                InkWell(
                  key: const Key('cockpit_ping_button'),
                  onTap: widget.isPinging ? null : widget.onPing,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.darkBgSurface.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      border: Border.all(color: AppColors.darkBorderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.isPinging) ...[
                          const SizedBox(
                            width: 11,
                            height: 11,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color: AppColors.darkAccentPrimary,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            widget.lastPingMs != null
                                ? '${s.pingAction} · ${widget.lastPingMs} ms'
                                : s.pingAction,
                            style: AppTypography.monoBadge(
                              context,
                              color: AppColors.darkTextSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Center OLED Eyes + Activity overlay
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OledEyeWidget(
                  mood: widget.mood,
                  curiosity: widget.curiosity,
                  isOnline: true,
                  width: 170,
                  height: 86,
                ),
                if (widget.pipelineState != 'idle') ...[
                  const SizedBox(height: 8),
                  AnimatedBuilder(
                    animation: _activityController,
                    builder: (context, _) => _PipelineActivityStrip(
                      state: widget.pipelineState,
                      phase: _activityController.value,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Bottom caption / spoken snippet
          Positioned(
            bottom: 10,
            left: 16,
            right: 16,
            child: Text(
              widget.spokenSnippet != null && widget.spokenSnippet!.isNotEmpty
                  ? widget.spokenSnippet!
                  : '128 × 64 OLED · ${widget.isOnline ? 'LIVE' : 'STANDBY'}',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.monoBadge(
                context,
                color: AppColors.darkTextMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DotMatrixPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1A2438).withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;
    const step = 12.0;
    for (double x = 8; x < size.width; x += step) {
      for (double y = 8; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 0.9, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PipelineActivityStrip extends StatelessWidget {
  const _PipelineActivityStrip({
    required this.state,
    required this.phase,
  });

  final String state;
  final double phase;

  @override
  Widget build(BuildContext context) {
    if (state == 'thinking') {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(4, (i) {
          final wave =
              0.4 + 0.6 * math.sin((phase * 2 * math.pi) + (i * 0.9)).abs();
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: AppColors.stateThinking.withValues(alpha: wave),
              shape: BoxShape.circle,
            ),
          );
        }),
      );
    }

    final barColor = state == 'listening'
        ? AppColors.stateListening
        : AppColors.stateSpeaking;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(9, (i) {
        final h = 4 +
            14 *
                math
                    .sin((phase * 2 * math.pi) + (i * 0.7))
                    .abs();
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          width: 3,
          height: h,
          decoration: BoxDecoration(
            color: barColor,
            borderRadius: BorderRadius.circular(99),
          ),
        );
      }),
    );
  }
}
