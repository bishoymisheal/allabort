import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Animated OLED eye preview matching ALLABORT's 128×64 OLED expression style.
/// Supports DEFAULT, HAPPY, ANGRY, TIRED moods, curiosity asymmetric eye + badge,
/// 250ms easeOutCubic transitions, and natural idle blink every 3.5–5s.
class OledEyeWidget extends StatefulWidget {
  const OledEyeWidget({
    super.key,
    required this.mood,
    this.curiosity = false,
    this.isOnline = true,
    this.width = 56,
    this.height = 42,
    this.enableBlink = true,
  });

  final String mood;
  final bool curiosity;
  final bool isOnline;
  final double width;
  final double height;
  final bool enableBlink;

  static Color colorForMood(String mood, {bool isOnline = true}) {
    if (!isOnline) return AppColors.darkTextMuted;
    switch (mood.toUpperCase()) {
      case 'HAPPY':
        return AppColors.moodHappy;
      case 'ANGRY':
        return AppColors.moodAngry;
      case 'TIRED':
        return AppColors.moodTired;
      default:
        return AppColors.moodDefault;
    }
  }

  @override
  State<OledEyeWidget> createState() => _OledEyeWidgetState();
}

class _OledEyeWidgetState extends State<OledEyeWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _blinkController;
  Timer? _blinkTimer;
  final _random = math.Random();

  @override
  void initState() {
    super.initState();
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    );
    _scheduleNextBlink();
  }

  @override
  void didUpdateWidget(covariant OledEyeWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enableBlink != widget.enableBlink ||
        oldWidget.isOnline != widget.isOnline) {
      _blinkTimer?.cancel();
      _scheduleNextBlink();
    }
  }

  void _scheduleNextBlink() {
    if (!widget.enableBlink || !widget.isOnline) return;
    final delayMs = 3500 + _random.nextInt(1500);
    _blinkTimer = Timer(Duration(milliseconds: delayMs), () async {
      if (!mounted) return;
      await _blinkController.forward();
      if (!mounted) return;
      await _blinkController.reverse();
      _scheduleNextBlink();
    });
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _blinkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final eyeColor = OledEyeWidget.colorForMood(
      widget.mood,
      isOnline: widget.isOnline,
    );
    final disableAnimations = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return AnimatedContainer(
      duration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: AppColors.darkBgPrimary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: widget.isOnline
              ? eyeColor.withValues(alpha: 0.35)
              : AppColors.darkBorderSubtle,
          width: 1,
        ),
        boxShadow: widget.isOnline
            ? [
                BoxShadow(
                  color: eyeColor.withValues(alpha: 0.14),
                  blurRadius: 10,
                  spreadRadius: 0,
                ),
              ]
            : null,
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _blinkController,
              builder: (context, _) {
                return CustomPaint(
                  painter: _OledEyesPainter(
                    mood: widget.mood.toUpperCase(),
                    curiosity: widget.curiosity,
                    color: eyeColor,
                    blinkProgress: disableAnimations ? 0 : _blinkController.value,
                  ),
                );
              },
            ),
          ),
          if (widget.curiosity && widget.isOnline)
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: AppColors.curiosity,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.curiosity.withValues(alpha: 0.6),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OledEyesPainter extends CustomPainter {
  _OledEyesPainter({
    required this.mood,
    required this.curiosity,
    required this.color,
    required this.blinkProgress,
  });

  final String mood;
  final bool curiosity;
  final Color color;
  final double blinkProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final centerY = size.height * 0.52;
    final leftX = size.width * 0.33;
    final rightX = size.width * 0.67;
    final eyeW = size.width * 0.20;
    final eyeH = size.height * 0.36;

    final openness = (1.0 - blinkProgress * 0.88).clamp(0.12, 1.0);

    // Curiosity raises and slightly enlarges the right eye
    final rightScale = curiosity ? 1.15 : 1.0;
    final rightOffsetY = curiosity ? -size.height * 0.06 : 0.0;

    switch (mood) {
      case 'HAPPY':
        _drawHappyEye(canvas, Offset(leftX, centerY), eyeW, eyeH * openness, color);
        _drawHappyEye(
          canvas,
          Offset(rightX, centerY + rightOffsetY),
          eyeW * rightScale,
          eyeH * openness * rightScale,
          color,
        );
        break;
      case 'ANGRY':
        _drawAngryEye(
          canvas,
          Offset(leftX, centerY),
          eyeW,
          eyeH * openness,
          paint,
          isLeft: true,
        );
        _drawAngryEye(
          canvas,
          Offset(rightX, centerY + rightOffsetY),
          eyeW * rightScale,
          eyeH * openness * rightScale,
          paint,
          isLeft: false,
        );
        break;
      case 'TIRED':
        _drawTiredEye(canvas, Offset(leftX, centerY), eyeW, eyeH * openness, paint);
        _drawTiredEye(
          canvas,
          Offset(rightX, centerY + rightOffsetY),
          eyeW * rightScale,
          eyeH * openness * rightScale,
          paint,
        );
        break;
      default:
        _drawDefaultEye(canvas, Offset(leftX, centerY), eyeW, eyeH * openness, paint);
        _drawDefaultEye(
          canvas,
          Offset(rightX, centerY + rightOffsetY),
          eyeW * rightScale,
          eyeH * openness * rightScale,
          paint,
        );
    }
  }

  void _drawDefaultEye(
    Canvas canvas,
    Offset center,
    double w,
    double h,
    Paint paint,
  ) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: w, height: h),
      Radius.circular(w * 0.35),
    );
    canvas.drawRRect(rect, paint);
  }

  void _drawHappyEye(
    Canvas canvas,
    Offset center,
    double w,
    double h,
    Color color,
  ) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.28).clamp(2.0, 4.0)
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    final rect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + h * 0.2),
      width: w * 1.15,
      height: h * 1.0,
    );
    canvas.drawArc(rect, math.pi, math.pi, false, stroke);
  }

  void _drawAngryEye(
    Canvas canvas,
    Offset center,
    double w,
    double h,
    Paint paint, {
    required bool isLeft,
  }) {
    final left = center.dx - w / 2;
    final right = center.dx + w / 2;
    final top = center.dy - h / 2;
    final bottom = center.dy + h / 2;
    final slant = h * 0.38;

    final path = Path();
    if (isLeft) {
      path.moveTo(left, top);
      path.lineTo(right, top + slant);
      path.lineTo(right, bottom);
      path.lineTo(left, bottom);
    } else {
      path.moveTo(left, top + slant);
      path.lineTo(right, top);
      path.lineTo(right, bottom);
      path.lineTo(left, bottom);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  void _drawTiredEye(
    Canvas canvas,
    Offset center,
    double w,
    double h,
    Paint paint,
  ) {
    final tiredH = (h * 0.42).clamp(2.5, h);
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + h * 0.15),
        width: w * 1.1,
        height: tiredH,
      ),
      Radius.circular(tiredH * 0.5),
    );
    canvas.drawRRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _OledEyesPainter oldDelegate) {
    return oldDelegate.mood != mood ||
        oldDelegate.curiosity != curiosity ||
        oldDelegate.color != color ||
        oldDelegate.blinkProgress != blinkProgress;
  }
}
