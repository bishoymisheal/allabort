import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../app/l10n/app_strings.dart';
import '../../../core/storage/app_preferences.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/oled_eye_widget.dart';
import '../../../core/widgets/robot_top_status_bar.dart';
import '../../../data/models/robot_device.dart';
import '../controllers/dashboard_controller.dart';
import '../widgets/hero_oled_card.dart';

/// Page 2 — Live Robot Cockpit (`DashboardPage`, FE3).
class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({
    super.key,
    required this.onOpenSettings,
    required this.onOpenDevicesFleet,
  });

  final VoidCallback onOpenSettings;
  final VoidCallback onOpenDevicesFleet;

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  final _quickSpeakController = TextEditingController();
  double _customFreq = 1200;
  double _customDuration = 240;

  @override
  void dispose() {
    _quickSpeakController.dispose();
    super.dispose();
  }

  Future<void> _sendQuickSpeak([String? overrideText]) async {
    final text = (overrideText ?? _quickSpeakController.text).trim();
    if (text.isEmpty) return;
    if (overrideText == null) {
      _quickSpeakController.clear();
    }
    try {
      await ref.read(dashboardControllerProvider.notifier).quickSpeak(text);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _confirmReboot() async {
    final s = AppStrings.of(context);
    final colors = context.allabortColors;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(color: colors.offline.withValues(alpha: 0.45)),
        ),
        title: Text(
          s.rebootConfirmTitle,
          style: AppTypography.sectionHeader(ctx),
        ),
        content: Text(
          s.rebootConfirmBody,
          style: AppTypography.body(ctx, color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            key: const Key('confirm_reboot_button'),
            style: FilledButton.styleFrom(backgroundColor: colors.offline),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.rebootAction),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await ref.read(dashboardControllerProvider.notifier).rebootRobot();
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
    final state = ref.watch(dashboardControllerProvider);
    final device = state.device;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: colors.accentPrimary,
          backgroundColor: colors.bgSurface,
          onRefresh: () => ref
              .read(dashboardControllerProvider.notifier)
              .loadDevice(prefs.activeDeviceId),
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
                onOpenSettings: widget.onOpenSettings,
                onOpenDevicesFleet: widget.onOpenDevicesFleet,
              ),
              const SizedBox(height: AppSpacing.md),

              Text(
                s.cockpitTitle,
                style: AppTypography.displayTitle(context),
              ),
              const SizedBox(height: 2),
              Text(
                s.cockpitSubtitle(device?.name ?? s.appName),
                style: AppTypography.caption(context),
              ),
              const SizedBox(height: AppSpacing.md),

              if (prefs.activeDeviceId == null)
                _CockpitEmptyCard(
                  icon: Icons.smart_toy_outlined,
                  title: s.noActiveDeviceTitle,
                  body: s.noActiveDeviceBody,
                  actionLabel: s.openDevicesList,
                  onAction: widget.onOpenDevicesFleet,
                )
              else if (state.isLoading && device == null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                  child: Center(
                    child:
                        CircularProgressIndicator(color: colors.accentPrimary),
                  ),
                )
              else if (state.errorMessage != null && device == null)
                _CockpitEmptyCard(
                  icon: Icons.cloud_off_rounded,
                  iconColor: colors.offline,
                  title: s.serverUnreachable,
                  body: state.errorMessage!,
                  actionLabel: s.retry,
                  onAction: () => ref
                      .read(dashboardControllerProvider.notifier)
                      .loadDevice(prefs.activeDeviceId),
                )
              else if (device != null) ...[
                // Offline queueing notice (Section 6.3 of FRONTEND_README)
                if (!device.isOnline) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 16,
                          color: AppColors.warning,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.offlineQueueBanner,
                            style: AppTypography.caption(
                              context,
                              color: AppColors.warning,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // 1. Hero 128×64 OLED Simulator Card
                HeroOledCard(
                  mood: device.currentMood,
                  curiosity: device.curiosity,
                  isOnline: device.isOnline,
                  pipelineState: state.pipelineState,
                  spokenSnippet: state.spokenSnippet,
                  lastPingMs: state.lastPingMs,
                  isPinging: state.isPinging,
                  onPing: () =>
                      ref.read(dashboardControllerProvider.notifier).pingRobot(),
                ),
                const SizedBox(height: AppSpacing.lg),

                // 2. Eye expression 2×2 tactile grid
                Text(
                  s.eyeExpressionTitle,
                  style: AppTypography.sectionHeader(context),
                ),
                const SizedBox(height: AppSpacing.sm),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: AppSpacing.sm,
                  crossAxisSpacing: AppSpacing.sm,
                  childAspectRatio: 2.05,
                  children: RobotMoods.all.map((mood) {
                    final active = device.currentMood == mood;
                    final moodColor = OledEyeWidget.colorForMood(mood);
                    return InkWell(
                      key: Key('cockpit_mood_$mood'),
                      onTap: () => ref
                          .read(dashboardControllerProvider.notifier)
                          .setEyes(mood: mood, curiosity: device.curiosity),
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: colors.bgSurface,
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          border: Border.all(
                            color: active ? moodColor : colors.borderSubtle,
                            width: active ? 1.5 : 1,
                          ),
                          boxShadow: active
                              ? [
                                  BoxShadow(
                                    color: moodColor.withValues(alpha: 0.14),
                                    blurRadius: 12,
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          children: [
                            OledEyeWidget(
                              mood: mood,
                              isOnline: true,
                              enableBlink: false,
                              width: 44,
                              height: 32,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.moodLabel(mood),
                                    style: AppTypography.cardTitle(context),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (active) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      s.activeBadge,
                                      style: AppTypography.monoBadge(
                                        context,
                                        color: moodColor,
                                      ).copyWith(fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.sm),

                // 3. Curiosity mode + inline command delivery feedback
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: colors.bgSurface,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(
                      color: device.curiosity
                          ? AppColors.curiosity.withValues(alpha: 0.5)
                          : colors.borderSubtle,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.curiosityModeTitle,
                              style: AppTypography.cardTitle(context),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _deliveryFeedbackText(state, s),
                              style: AppTypography.caption(
                                context,
                                color: _deliveryFeedbackColor(state, colors),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        key: const Key('cockpit_curiosity_switch'),
                        value: device.curiosity,
                        onChanged: (val) => ref
                            .read(dashboardControllerProvider.notifier)
                            .setEyes(mood: device.currentMood, curiosity: val),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // 4. Quick speak card
                Text(
                  s.quickSpeakTitle,
                  style: AppTypography.sectionHeader(context),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: colors.bgSurface,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        key: const Key('cockpit_quick_speak_input'),
                        controller: _quickSpeakController,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendQuickSpeak(),
                        decoration: InputDecoration(hintText: s.quickSpeakHint),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: s.quickSpeakPhrases.map((phrase) {
                          return ActionChip(
                            label: Text(phrase),
                            backgroundColor: colors.bgElevated,
                            side: BorderSide(color: colors.borderSubtle),
                            labelStyle: AppTypography.caption(
                              context,
                              color: colors.textSecondary,
                            ),
                            onPressed: () => _sendQuickSpeak(phrase),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ElevatedButton(
                        key: const Key('cockpit_speak_now_button'),
                        onPressed: () => _sendQuickSpeak(),
                        child: Text(s.speakNow),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // 5. Buzzer soundboard + Custom tone
                Text(
                  s.buzzerSoundboardTitle,
                  style: AppTypography.sectionHeader(context),
                ),
                const SizedBox(height: AppSpacing.sm),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: AppSpacing.xs,
                  crossAxisSpacing: AppSpacing.xs,
                  childAspectRatio: 2.8,
                  children: [
                    _BuzzerPresetButton(
                      key: const Key('buzzer_happy'),
                      label: s.happyChime,
                      onTap: () => ref
                          .read(dashboardControllerProvider.notifier)
                          .playBuzzer(
                            freq: 1318,
                            durationMs: 140,
                            pattern: 'happy',
                          ),
                    ),
                    _BuzzerPresetButton(
                      key: const Key('buzzer_beep'),
                      label: s.quickBeep,
                      onTap: () => ref
                          .read(dashboardControllerProvider.notifier)
                          .playBuzzer(
                            freq: 1000,
                            durationMs: 120,
                            pattern: 'beep',
                          ),
                    ),
                    _BuzzerPresetButton(
                      key: const Key('buzzer_alert'),
                      label: s.alertTone,
                      onTap: () => ref
                          .read(dashboardControllerProvider.notifier)
                          .playBuzzer(
                            freq: 1800,
                            durationMs: 300,
                            pattern: 'alert',
                          ),
                    ),
                    _BuzzerPresetButton(
                      key: const Key('buzzer_boop'),
                      label: s.lowBoop,
                      onTap: () => ref
                          .read(dashboardControllerProvider.notifier)
                          .playBuzzer(
                            freq: 330,
                            durationMs: 220,
                            pattern: 'angry',
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),

                // Custom tone sliders
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: colors.bgSurface,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        s.customToneTitle,
                        style: AppTypography.cardTitle(context),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            s.frequencyLabel,
                            style: AppTypography.caption(context),
                          ),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              '${NumberFormat('#,###').format(_customFreq.round())} Hz',
                              style: AppTypography.monoBody(
                                context,
                                color: colors.accentPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: _customFreq,
                        min: 200,
                        max: 4000,
                        divisions: 76,
                        onChanged: (v) => setState(() => _customFreq = v),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            s.durationLabel,
                            style: AppTypography.caption(context),
                          ),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              '${_customDuration.round()} ms',
                              style: AppTypography.monoBody(
                                context,
                                color: colors.accentPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: _customDuration,
                        min: 50,
                        max: 1000,
                        divisions: 38,
                        onChanged: (v) => setState(() => _customDuration = v),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      ElevatedButton(
                        key: const Key('cockpit_play_tone_button'),
                        onPressed: () => ref
                            .read(dashboardControllerProvider.notifier)
                            .playBuzzer(
                              freq: _customFreq.round(),
                              durationMs: _customDuration.round(),
                              pattern: 'custom',
                            ),
                        child: Text(s.playTone),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // 6. Hardware quick actions: Volume + Sync config + Reboot
                Text(
                  s.hardwareSectionTitle,
                  style: AppTypography.sectionHeader(context),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: colors.bgSurface,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            s.speakerVolumeLabel,
                            style: AppTypography.cardTitle(context),
                          ),
                          Text(
                            '${state.localVolume}%',
                            style: AppTypography.monoBody(
                              context,
                              color: colors.accentPrimary,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        key: const Key('cockpit_volume_slider'),
                        value: state.localVolume.toDouble(),
                        min: 0,
                        max: 100,
                        divisions: 100,
                        onChanged: (v) => ref
                            .read(dashboardControllerProvider.notifier)
                            .setVolumeDebounced(v.round()),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              key: const Key('cockpit_sync_config_button'),
                              onPressed: () => ref
                                  .read(dashboardControllerProvider.notifier)
                                  .syncConfig(),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                backgroundColor: colors.bgElevated,
                              ),
                              child: Text(s.syncConfigAction),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: OutlinedButton(
                              key: const Key('cockpit_reboot_button'),
                              onPressed: _confirmReboot,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                foregroundColor: colors.offline,
                                backgroundColor:
                                    colors.offline.withValues(alpha: 0.12),
                                side: BorderSide(
                                  color: colors.offline.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Text(s.rebootAction),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _deliveryFeedbackText(DashboardState state, AppStrings s) {
    final suffix =
        state.lastCommandType != null ? ' · ${state.lastCommandType}' : '';
    return switch (state.commandDelivery) {
      CommandDeliveryState.sending => '${s.cmdFeedbackSending}$suffix',
      CommandDeliveryState.sent => '${s.cmdFeedbackSent}$suffix',
      CommandDeliveryState.pending => '${s.cmdFeedbackPending}$suffix',
      CommandDeliveryState.ack => '${s.cmdFeedbackAck}$suffix',
      CommandDeliveryState.failed => '${s.cmdFeedbackFailed}$suffix',
      CommandDeliveryState.idle =>
        state.device?.curiosity == true ? 'Curiosity ON' : 'Ready',
    };
  }

  Color _deliveryFeedbackColor(DashboardState state, AllabortColors colors) {
    return switch (state.commandDelivery) {
      CommandDeliveryState.ack => AppColors.online,
      CommandDeliveryState.sent ||
      CommandDeliveryState.sending =>
        colors.accentPrimary,
      CommandDeliveryState.pending => AppColors.warning,
      CommandDeliveryState.failed => colors.offline,
      CommandDeliveryState.idle => colors.textSecondary,
    };
  }
}

class _BuzzerPresetButton extends StatelessWidget {
  const _BuzzerPresetButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: colors.bgSurface,
        foregroundColor: colors.textPrimary,
        side: BorderSide(color: colors.borderSubtle),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _CockpitEmptyCard extends StatelessWidget {
  const _CockpitEmptyCard({
    required this.icon,
    required this.title,
    required this.body,
    this.iconColor,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;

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
          Icon(icon, size: 40, color: iconColor ?? colors.textMuted),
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
          const SizedBox(height: AppSpacing.md),
          OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}
