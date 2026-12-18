import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens strictly aligned with ALLABORT_UIUX_Blueprint_AR_v1.pdf & FE1_TASK.md.
abstract final class AppColors {
  // Dark OLED Theme (Default)
  static const Color darkBgPrimary = Color(0xFF0B0F17);
  static const Color darkBgSurface = Color(0xFF131A26);
  static const Color darkBgElevated = Color(0xFF1B2434);
  static const Color darkBorderSubtle = Color(0xFF243044);
  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkTextMuted = Color(0xFF64748B);
  static const Color darkAccentPrimary = Color(0xFF00E5FF);
  static const Color darkAccentSecondary = Color(0xFF2EF2B2);

  // Light Theme (Optional Toggle)
  static const Color lightBgPrimary = Color(0xFFF8FAFC);
  static const Color lightBgSurface = Color(0xFFFFFFFF);
  static const Color lightBgElevated = Color(0xFFEEF2F7);
  static const Color lightBorderSubtle = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);
  static const Color lightTextMuted = Color(0xFF94A3B8);
  static const Color lightAccentPrimary = Color(0xFF0284C7);
  static const Color lightAccentSecondary = Color(0xFF059669);

  // Semantic Mood & Robot State Palette
  static const Color moodDefault = Color(0xFF00E5FF);
  static const Color moodHappy = Color(0xFF2EF2B2);
  static const Color moodAngry = Color(0xFFEF4444);
  static const Color moodTired = Color(0xFFF59E0B);
  static const Color curiosity = Color(0xFFA855F7);

  static const Color stateListening = Color(0xFF06B6D4);
  static const Color stateThinking = Color(0xFF8B5CF6);
  static const Color stateSpeaking = Color(0xFF10B981);

  static const Color online = Color(0xFF22C55E);
  static const Color offline = Color(0xFFF43F5E);
  static const Color warning = Color(0xFFF59E0B);
}

abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
}

abstract final class AppRadii {
  static const double oledCard = 24;
  static const double card = 18;
  static const double control = 14;
  static const double pill = 999;
}

/// ThemeExtension providing ALLABORT surface/border/accent tokens for both Dark & Light modes.
@immutable
class AllabortColors extends ThemeExtension<AllabortColors> {
  const AllabortColors({
    required this.bgPrimary,
    required this.bgSurface,
    required this.bgElevated,
    required this.borderSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accentPrimary,
    required this.accentSecondary,
    required this.online,
    required this.offline,
  });

  final Color bgPrimary;
  final Color bgSurface;
  final Color bgElevated;
  final Color borderSubtle;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accentPrimary;
  final Color accentSecondary;
  final Color online;
  final Color offline;

  static const dark = AllabortColors(
    bgPrimary: AppColors.darkBgPrimary,
    bgSurface: AppColors.darkBgSurface,
    bgElevated: AppColors.darkBgElevated,
    borderSubtle: AppColors.darkBorderSubtle,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textMuted: AppColors.darkTextMuted,
    accentPrimary: AppColors.darkAccentPrimary,
    accentSecondary: AppColors.darkAccentSecondary,
    online: AppColors.online,
    offline: AppColors.offline,
  );

  static const light = AllabortColors(
    bgPrimary: AppColors.lightBgPrimary,
    bgSurface: AppColors.lightBgSurface,
    bgElevated: AppColors.lightBgElevated,
    borderSubtle: AppColors.lightBorderSubtle,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textMuted: AppColors.lightTextMuted,
    accentPrimary: AppColors.lightAccentPrimary,
    accentSecondary: AppColors.lightAccentSecondary,
    online: AppColors.online,
    offline: AppColors.offline,
  );

  @override
  AllabortColors copyWith({
    Color? bgPrimary,
    Color? bgSurface,
    Color? bgElevated,
    Color? borderSubtle,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accentPrimary,
    Color? accentSecondary,
    Color? online,
    Color? offline,
  }) {
    return AllabortColors(
      bgPrimary: bgPrimary ?? this.bgPrimary,
      bgSurface: bgSurface ?? this.bgSurface,
      bgElevated: bgElevated ?? this.bgElevated,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accentPrimary: accentPrimary ?? this.accentPrimary,
      accentSecondary: accentSecondary ?? this.accentSecondary,
      online: online ?? this.online,
      offline: offline ?? this.offline,
    );
  }

  @override
  AllabortColors lerp(ThemeExtension<AllabortColors>? other, double t) {
    if (other is! AllabortColors) return this;
    return AllabortColors(
      bgPrimary: Color.lerp(bgPrimary, other.bgPrimary, t)!,
      bgSurface: Color.lerp(bgSurface, other.bgSurface, t)!,
      bgElevated: Color.lerp(bgElevated, other.bgElevated, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accentPrimary: Color.lerp(accentPrimary, other.accentPrimary, t)!,
      accentSecondary: Color.lerp(accentSecondary, other.accentSecondary, t)!,
      online: Color.lerp(online, other.online, t)!,
      offline: Color.lerp(offline, other.offline, t)!,
    );
  }
}

extension AllabortThemeContext on BuildContext {
  AllabortColors get allabortColors =>
      Theme.of(this).extension<AllabortColors>() ?? AllabortColors.dark;

  bool get isRtl => Directionality.of(this) == TextDirection.rtl;
}

abstract final class AppTypography {
  static TextStyle displayTitle(BuildContext context, {Color? color}) {
    final c = color ?? context.allabortColors.textPrimary;
    return context.isRtl
        ? GoogleFonts.cairo(
            fontSize: 26,
            height: 32 / 26,
            fontWeight: FontWeight.w700,
            color: c,
          )
        : GoogleFonts.spaceGrotesk(
            fontSize: 26,
            height: 32 / 26,
            fontWeight: FontWeight.w700,
            color: c,
          );
  }

  static TextStyle sectionHeader(BuildContext context, {Color? color}) {
    final c = color ?? context.allabortColors.textPrimary;
    return context.isRtl
        ? GoogleFonts.cairo(
            fontSize: 18,
            height: 24 / 18,
            fontWeight: FontWeight.w600,
            color: c,
          )
        : GoogleFonts.spaceGrotesk(
            fontSize: 18,
            height: 24 / 18,
            fontWeight: FontWeight.w600,
            color: c,
          );
  }

  static TextStyle cardTitle(BuildContext context, {Color? color}) {
    final c = color ?? context.allabortColors.textPrimary;
    return context.isRtl
        ? GoogleFonts.cairo(
            fontSize: 15,
            height: 20 / 15,
            fontWeight: FontWeight.w600,
            color: c,
          )
        : GoogleFonts.inter(
            fontSize: 15,
            height: 20 / 15,
            fontWeight: FontWeight.w600,
            color: c,
          );
  }

  static TextStyle body(BuildContext context, {Color? color}) {
    final c = color ?? context.allabortColors.textPrimary;
    return context.isRtl
        ? GoogleFonts.cairo(
            fontSize: 14,
            height: 21 / 14,
            fontWeight: FontWeight.w400,
            color: c,
          )
        : GoogleFonts.inter(
            fontSize: 14,
            height: 21 / 14,
            fontWeight: FontWeight.w400,
            color: c,
          );
  }

  static TextStyle caption(BuildContext context, {Color? color}) {
    final c = color ?? context.allabortColors.textSecondary;
    return context.isRtl
        ? GoogleFonts.cairo(
            fontSize: 12,
            height: 16 / 12,
            fontWeight: FontWeight.w500,
            color: c,
          )
        : GoogleFonts.inter(
            fontSize: 12,
            height: 16 / 12,
            fontWeight: FontWeight.w500,
            color: c,
          );
  }

  static TextStyle monoBadge(BuildContext context, {Color? color}) {
    final c = color ?? context.allabortColors.textSecondary;
    return GoogleFonts.jetBrainsMono(
      fontSize: 11,
      height: 14 / 11,
      fontWeight: FontWeight.w500,
      color: c,
    );
  }

  static TextStyle monoBody(BuildContext context, {Color? color}) {
    final c = color ?? context.allabortColors.textPrimary;
    return GoogleFonts.jetBrainsMono(
      fontSize: 13,
      height: 18 / 13,
      fontWeight: FontWeight.w500,
      color: c,
    );
  }
}
