import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/l10n/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../data/models/robot_device.dart';

/// ESP32 Firmware Connection Card matching Page 06 of ALLABORT_UIUX_Blueprint_AR_v1.pdf.
/// Keeps `api_token` masked by default with explicit Reveal and Copy controls,
/// and supports Base64 JSON vs Binary WAV Robot WebSocket URLs.
class Esp32FirmwareCard extends StatefulWidget {
  const Esp32FirmwareCard({
    super.key,
    required this.device,
    required this.wsOrigin,
  });

  final RobotDevice device;
  final String wsOrigin;

  @override
  State<Esp32FirmwareCard> createState() => _Esp32FirmwareCardState();
}

class _Esp32FirmwareCardState extends State<Esp32FirmwareCard> {
  bool _tokenRevealed = false;
  bool _binaryWavMode = false;

  String get _realWsUrl {
    final base =
        '${widget.wsOrigin}/ws/robot/${widget.device.deviceId}/?token=${widget.device.apiToken}';
    return _binaryWavMode ? '$base&audio_mode=binary' : base;
  }

  String get _displayWsUrl {
    final tokenPart = _tokenRevealed ? widget.device.apiToken : '••••••••';
    final base =
        '${widget.wsOrigin}/ws/robot/${widget.device.deviceId}/?token=$tokenPart';
    return _binaryWavMode ? '$base&audio_mode=binary' : base;
  }

  Future<void> _copy(String value, AppStrings s) async {
    await Clipboard.setData(ClipboardData(text: value));
    HapticFeedback.lightImpact();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.copied)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final maskedToken = '•' * 20;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.esp32FirmwareSection,
            style: AppTypography.sectionHeader(context),
          ),
          const SizedBox(height: AppSpacing.md),

          // Device ID row
          Text(s.deviceIdLabel, style: AppTypography.caption(context)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _MonoReadonlyBox(text: widget.device.deviceId),
              ),
              const SizedBox(width: AppSpacing.xs),
              _SmallActionButton(
                label: s.copy,
                accent: true,
                onTap: () => _copy(widget.device.deviceId, s),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // API token row (masked by default)
          Text(s.apiTokenLabel, style: AppTypography.caption(context)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _MonoReadonlyBox(
                  key: const Key('esp32_api_token_box'),
                  text: _tokenRevealed
                      ? (widget.device.apiToken.isEmpty
                          ? '—'
                          : widget.device.apiToken)
                      : maskedToken,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              _SmallActionButton(
                key: const Key('esp32_reveal_token_button'),
                label: _tokenRevealed ? s.hide : s.reveal,
                onTap: () => setState(() => _tokenRevealed = !_tokenRevealed),
              ),
              const SizedBox(width: 6),
              _SmallActionButton(
                label: s.copy,
                accent: true,
                onTap: () => _copy(widget.device.apiToken, s),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // WebSocket URL row
          Text(s.wsUrlLabel, style: AppTypography.caption(context)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _MonoReadonlyBox(
                  key: const Key('esp32_ws_url_box'),
                  text: _displayWsUrl,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              _SmallActionButton(
                label: s.copy,
                accent: true,
                onTap: () => _copy(_realWsUrl, s),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Base64 JSON vs Binary WAV toggle pills
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              ChoiceChip(
                key: const Key('esp32_base64_chip'),
                label: Text(s.base64JsonMode),
                selected: !_binaryWavMode,
                onSelected: (_) => setState(() => _binaryWavMode = false),
                selectedColor: colors.accentPrimary.withValues(alpha: 0.16),
                backgroundColor: colors.bgElevated,
                side: BorderSide(
                  color: !_binaryWavMode
                      ? colors.accentPrimary
                      : colors.borderSubtle,
                ),
                labelStyle: AppTypography.caption(
                  context,
                  color: !_binaryWavMode
                      ? colors.accentPrimary
                      : colors.textSecondary,
                ),
              ),
              ChoiceChip(
                key: const Key('esp32_binary_chip'),
                label: Text(s.binaryWavMode),
                selected: _binaryWavMode,
                onSelected: (_) => setState(() => _binaryWavMode = true),
                selectedColor: colors.accentPrimary.withValues(alpha: 0.16),
                backgroundColor: colors.bgElevated,
                side: BorderSide(
                  color: _binaryWavMode
                      ? colors.accentPrimary
                      : colors.borderSubtle,
                ),
                labelStyle: AppTypography.caption(
                  context,
                  color: _binaryWavMode
                      ? colors.accentPrimary
                      : colors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(s.tokenMaskedHint, style: AppTypography.caption(context)),
        ],
      ),
    );
  }
}

class _MonoReadonlyBox extends StatelessWidget {
  const _MonoReadonlyBox({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: colors.bgPrimary,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text(
          text,
          style: AppTypography.monoBadge(context, color: colors.textPrimary),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _SmallActionButton extends StatelessWidget {
  const _SmallActionButton({
    super.key,
    required this.label,
    required this.onTap,
    this.accent = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: Container(
        constraints: const BoxConstraints(minHeight: 42, minWidth: 56),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: accent
              ? colors.accentPrimary.withValues(alpha: 0.12)
              : colors.bgElevated,
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(
            color: accent
                ? colors.accentPrimary.withValues(alpha: 0.35)
                : colors.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.caption(
            context,
            color: accent ? colors.accentPrimary : colors.textPrimary,
          ).copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
