import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../../app/l10n/app_strings.dart';
import '../../../core/storage/app_preferences.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/oled_eye_widget.dart';
import '../../../data/models/robot_device.dart';
import '../../../data/ws/robot_ws_service.dart';
import '../../devices/controllers/devices_controller.dart';
import '../controllers/settings_controller.dart';
import '../widgets/app_preferences_section.dart';
import '../widgets/esp32_firmware_card.dart';

const String _kCustomVoiceSentinel = '__custom_voice__';

/// Page 6 — Robot Brain, Voice & App Settings (`SettingsPage`).
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({
    super.key,
    required this.onBackToDevices,
  });

  final VoidCallback onBackToDevices;

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final _nameController = TextEditingController();
  final _promptController = TextEditingController();
  final _customVoiceController = TextEditingController();
  AudioPlayer? _audioPlayer;

  String _selectedVoiceDropdown = VoicePresets.defaultVoice;
  double _volume = 80;
  String _selectedMood = RobotMoods.defaultMood;
  bool _curiosity = false;
  String? _syncedDeviceId;
  DateTime? _syncedUpdatedAt;

  @override
  void dispose() {
    _audioPlayer?.dispose();
    _nameController.dispose();
    _promptController.dispose();
    _customVoiceController.dispose();
    super.dispose();
  }

  void _syncFormFromDevice(RobotDevice device) {
    if (_syncedDeviceId == device.deviceId &&
        _syncedUpdatedAt == device.updatedAt) {
      return;
    }
    _syncedDeviceId = device.deviceId;
    _syncedUpdatedAt = device.updatedAt;

    _nameController.text = device.name;
    _promptController.text = device.systemPrompt;
    _volume = device.volume.toDouble();
    _selectedMood = device.currentMood;
    _curiosity = device.curiosity;

    if (VoicePresets.isPreset(device.ttsVoice)) {
      _selectedVoiceDropdown = device.ttsVoice;
      _customVoiceController.clear();
    } else {
      _selectedVoiceDropdown = _kCustomVoiceSentinel;
      _customVoiceController.text = device.ttsVoice;
    }
  }

  String get _effectiveVoice {
    if (_selectedVoiceDropdown == _kCustomVoiceSentinel) {
      final custom = _customVoiceController.text.trim();
      return custom.isEmpty ? VoicePresets.defaultVoice : custom;
    }
    return _selectedVoiceDropdown;
  }

  Future<void> _saveRobotSettings(RobotDevice device) async {
    final s = AppStrings.of(context);
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.robotNameRequired)),
      );
      return;
    }

    try {
      await ref.read(settingsControllerProvider.notifier).saveDeviceSettings(
            deviceId: device.deviceId,
            name: _nameController.text.trim(),
            systemPrompt: _promptController.text.trim(),
            ttsVoice: _effectiveVoice,
            volume: _volume.round(),
            currentMood: _selectedMood,
            curiosity: _curiosity,
          );
      HapticFeedback.mediumImpact();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.settingsSaved)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _testVoice(RobotDevice device) async {
    final s = AppStrings.of(context);
    HapticFeedback.lightImpact();
    try {
      final audioUrl =
          await ref.read(settingsControllerProvider.notifier).testVoice(
                deviceId: device.deviceId,
                sampleText: s.testVoiceSample,
                voice: _effectiveVoice,
              );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.testVoiceSent)),
        );
      }
      if (audioUrl != null && audioUrl.isNotEmpty) {
        try {
          _audioPlayer ??= AudioPlayer();
          await _audioPlayer!.setVolume((_volume / 100.0).clamp(0.0, 1.0));
          await _audioPlayer!.setUrl(audioUrl);
          await _audioPlayer!.play();
        } catch (_) {
          // Ignore local playback failures if platform audio output is unavailable
        }
      }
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
    final wsState = ref.watch(robotWsProvider);
    final settingsState = ref.watch(settingsControllerProvider);
    final devicesState = ref.watch(devicesControllerProvider);

    final device = settingsState.device;
    if (device != null) {
      _syncFormFromDevice(device);
    }

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: colors.accentPrimary,
          backgroundColor: colors.bgSurface,
          onRefresh: () async {
            if (prefs.activeDeviceId != null) {
              await ref
                  .read(settingsControllerProvider.notifier)
                  .loadDevice(prefs.activeDeviceId);
            }
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.xxl,
            ),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              // Top bar: device pill, online/offline, WS status, back to devices
              _TopStatusBar(
                activeDeviceId: prefs.activeDeviceId,
                devices: devicesState.devices,
                isOnline: device?.isOnline ?? false,
                wsStatus: wsState.status,
                onBackToDevices: widget.onBackToDevices,
                onSwitchDevice: (d) async {
                  await ref
                      .read(devicesControllerProvider.notifier)
                      .selectDevice(d);
                },
              ),
              const SizedBox(height: AppSpacing.md),

              // Title
              Text(
                s.robotSettingsTitle,
                style: AppTypography.displayTitle(context),
              ),
              const SizedBox(height: 2),
              Text(
                s.robotSettingsSubtitle,
                style: AppTypography.caption(context),
              ),
              const SizedBox(height: AppSpacing.md),

              // Robot-specific sections
              if (prefs.activeDeviceId == null)
                _NoActiveDeviceCard(onOpenDevices: widget.onBackToDevices)
              else if (settingsState.isLoading && device == null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: Center(
                    child:
                        CircularProgressIndicator(color: colors.accentPrimary),
                  ),
                )
              else if (settingsState.errorMessage != null && device == null)
                _SettingsErrorCard(
                  message: settingsState.errorMessage!,
                  onRetry: () => ref
                      .read(settingsControllerProvider.notifier)
                      .loadDevice(prefs.activeDeviceId),
                )
              else if (device != null) ...[
                // 1. Identity & Personality
                _buildIdentityCard(context, s),
                const SizedBox(height: AppSpacing.md),

                // 2. Voice & Audio
                _buildVoiceAudioCard(context, s, device, settingsState),
                const SizedBox(height: AppSpacing.md),

                // 3. Resting Expression + Save Changes CTA
                _buildRestingExpressionCard(context, s, device, settingsState),
                const SizedBox(height: AppSpacing.md),

                // 4. ESP32 Firmware Connection Card
                Esp32FirmwareCard(
                  device: device,
                  wsOrigin: prefs.wsOrigin,
                ),
              ],

              const SizedBox(height: AppSpacing.md),

              // 5. Mobile App Preferences (always accessible even without active device)
              AppPreferencesSection(
                prefs: prefs,
                onSave: ({
                  required baseUrl,
                  required themeMode,
                  required localeCode,
                  required autoReconnect,
                }) async {
                  final oldUrl = prefs.normalizedBaseUrl;
                  await ref.read(appPreferencesProvider.notifier).saveAll(
                        baseUrl: baseUrl,
                        themeMode: themeMode,
                        localeCode: localeCode,
                        autoReconnect: autoReconnect,
                      );
                  if (oldUrl != baseUrl.replaceAll(RegExp(r'/+$'), '')) {
                    await ref
                        .read(devicesControllerProvider.notifier)
                        .initialize();
                    if (prefs.activeDeviceId != null) {
                      await ref
                          .read(settingsControllerProvider.notifier)
                          .loadDevice(prefs.activeDeviceId);
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIdentityCard(BuildContext context, AppStrings s) {
    final colors = context.allabortColors;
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
          Text(s.identitySection, style: AppTypography.sectionHeader(context)),
          const SizedBox(height: AppSpacing.md),
          Text(s.robotNameLabel, style: AppTypography.caption(context)),
          const SizedBox(height: 6),
          TextFormField(
            key: const Key('settings_robot_name_field'),
            controller: _nameController,
            decoration: InputDecoration(hintText: s.robotNameHint),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(s.systemPromptLabel, style: AppTypography.caption(context)),
          const SizedBox(height: 6),
          TextFormField(
            key: const Key('settings_system_prompt_field'),
            controller: _promptController,
            maxLines: 4,
            minLines: 3,
            decoration: InputDecoration(hintText: s.systemPromptHint),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: PersonaPresets.all.map((preset) {
              final active = _promptController.text.trim() == preset.prompt;
              return ActionChip(
                label: Text(preset.label(isArabic: s.isArabic)),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  setState(() => _promptController.text = preset.prompt);
                },
                backgroundColor: active
                    ? colors.accentPrimary.withValues(alpha: 0.16)
                    : colors.bgElevated,
                side: BorderSide(
                  color: active ? colors.accentPrimary : colors.borderSubtle,
                ),
                labelStyle: AppTypography.caption(
                  context,
                  color: active ? colors.accentPrimary : colors.textSecondary,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceAudioCard(
    BuildContext context,
    AppStrings s,
    RobotDevice device,
    SettingsState settingsState,
  ) {
    final colors = context.allabortColors;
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
            s.voiceAudioSection,
            style: AppTypography.sectionHeader(context),
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<String>(
            key: const Key('settings_voice_dropdown'),
            initialValue: _selectedVoiceDropdown,
            isExpanded: true,
            dropdownColor: colors.bgElevated,
            items: [
              ...VoicePresets.all.map(
                (v) => DropdownMenuItem<String>(
                  value: v.id,
                  child: Text(
                    v.label(isArabic: s.isArabic),
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(context),
                  ),
                ),
              ),
              DropdownMenuItem<String>(
                value: _kCustomVoiceSentinel,
                child: Text(
                  s.customVoiceOption,
                  style: AppTypography.body(
                    context,
                    color: colors.accentPrimary,
                  ),
                ),
              ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _selectedVoiceDropdown = val);
            },
          ),
          if (_selectedVoiceDropdown == _kCustomVoiceSentinel) ...[
            const SizedBox(height: AppSpacing.sm),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextFormField(
                key: const Key('settings_custom_voice_field'),
                controller: _customVoiceController,
                style: AppTypography.monoBody(context),
                decoration: InputDecoration(hintText: s.customVoiceHint),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(s.volumeLabel, style: AppTypography.cardTitle(context)),
              Text(
                '${_volume.round()}%',
                style: AppTypography.monoBody(
                  context,
                  color: colors.accentPrimary,
                ),
              ),
            ],
          ),
          Slider(
            key: const Key('settings_volume_slider'),
            value: _volume,
            min: 0,
            max: 100,
            divisions: 100,
            label: '${_volume.round()}%',
            onChanged: (val) => setState(() => _volume = val),
          ),
          const SizedBox(height: AppSpacing.xs),
          OutlinedButton.icon(
            key: const Key('settings_test_voice_button'),
            onPressed:
                settingsState.isTestingVoice ? null : () => _testVoice(device),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              backgroundColor: colors.bgElevated,
            ),
            icon: settingsState.isTestingVoice
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(Icons.volume_up_rounded, color: colors.accentPrimary),
            label: Text(s.testVoice),
          ),
        ],
      ),
    );
  }

  Widget _buildRestingExpressionCard(
    BuildContext context,
    AppStrings s,
    RobotDevice device,
    SettingsState settingsState,
  ) {
    final colors = context.allabortColors;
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
          Row(
            children: [
              Expanded(
                child: Text(
                  s.restingExpressionSection,
                  style: AppTypography.sectionHeader(context),
                ),
              ),
              OledEyeWidget(
                mood: _selectedMood,
                curiosity: _curiosity,
                isOnline: true,
                width: 64,
                height: 40,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: RobotMoods.all.map((mood) {
              final selected = _selectedMood == mood;
              final moodColor = OledEyeWidget.colorForMood(mood);
              return ChoiceChip(
                key: Key('settings_mood_$mood'),
                label: Text(s.moodLabel(mood)),
                selected: selected,
                onSelected: (_) {
                  HapticFeedback.lightImpact();
                  setState(() => _selectedMood = mood);
                },
                selectedColor: moodColor.withValues(alpha: 0.16),
                backgroundColor: colors.bgElevated,
                side: BorderSide(
                  color: selected ? moodColor : colors.borderSubtle,
                ),
                labelStyle: AppTypography.caption(
                  context,
                  color: selected ? moodColor : colors.textSecondary,
                ).copyWith(fontWeight: FontWeight.w600),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  s.curiosityMode,
                  style: AppTypography.cardTitle(context),
                ),
              ),
              Switch(
                key: const Key('settings_curiosity_switch'),
                value: _curiosity,
                onChanged: (val) {
                  HapticFeedback.lightImpact();
                  setState(() => _curiosity = val);
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ElevatedButton(
            key: const Key('settings_save_changes_button'),
            onPressed:
                settingsState.isSaving ? null : () => _saveRobotSettings(device),
            child: settingsState.isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(s.saveChanges),
          ),
        ],
      ),
    );
  }
}

class _TopStatusBar extends StatelessWidget {
  const _TopStatusBar({
    required this.activeDeviceId,
    required this.devices,
    required this.isOnline,
    required this.wsStatus,
    required this.onBackToDevices,
    required this.onSwitchDevice,
  });

  final String? activeDeviceId;
  final List<RobotDevice> devices;
  final bool isOnline;
  final WsConnectionStatus wsStatus;
  final VoidCallback onBackToDevices;
  final ValueChanged<RobotDevice> onSwitchDevice;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);

    final (wsLabel, wsColor) = switch (wsStatus) {
      WsConnectionStatus.connected => (s.wsLive, colors.accentPrimary),
      WsConnectionStatus.connecting ||
      WsConnectionStatus.reconnecting =>
        (s.wsReconnecting, AppColors.warning),
      WsConnectionStatus.disconnected => (s.wsOffline, colors.textMuted),
    };

    return Row(
      children: [
        IconButton(
          tooltip: s.devices,
          onPressed: onBackToDevices,
          style: IconButton.styleFrom(
            backgroundColor: colors.bgSurface,
            minimumSize: const Size(44, 44),
            side: BorderSide(color: colors.borderSubtle),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
          ),
          icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
        ),
        const SizedBox(width: AppSpacing.xs),
        if (activeDeviceId != null)
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  PopupMenuButton<RobotDevice>(
                    enabled: devices.isNotEmpty,
                    color: colors.bgElevated,
                    onSelected: onSwitchDevice,
                    itemBuilder: (_) => devices
                        .map(
                          (d) => PopupMenuItem<RobotDevice>(
                            value: d,
                            child: Text('${d.name} (${d.deviceId})'),
                          ),
                        )
                        .toList(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: colors.bgSurface,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        border: Border.all(color: colors.borderSubtle),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              activeDeviceId!,
                              style: AppTypography.monoBadge(
                                context,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_drop_down_rounded,
                            size: 16,
                            color: colors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _SmallPill(
                    label: isOnline ? s.online : s.offline,
                    color: isOnline ? AppColors.online : colors.offline,
                  ),
                  const SizedBox(width: 6),
                  _SmallPill(label: wsLabel, color: wsColor),
                ],
              ),
            ),
          )
        else
          Expanded(
            child: Text(s.devices, style: AppTypography.cardTitle(context)),
          ),
      ],
    );
  }
}

class _SmallPill extends StatelessWidget {
  const _SmallPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: AppTypography.caption(context, color: color)
            .copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _NoActiveDeviceCard extends StatelessWidget {
  const _NoActiveDeviceCard({required this.onOpenDevices});

  final VoidCallback onOpenDevices;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        children: [
          Icon(Icons.devices_other_rounded, size: 36, color: colors.textMuted),
          const SizedBox(height: AppSpacing.sm),
          Text(s.noActiveDeviceTitle, style: AppTypography.cardTitle(context)),
          const SizedBox(height: 6),
          Text(
            s.noActiveDeviceBody,
            style: AppTypography.caption(context),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton(
            onPressed: onOpenDevices,
            child: Text(s.openDevicesList),
          ),
        ],
      ),
    );
  }
}

class _SettingsErrorCard extends StatelessWidget {
  const _SettingsErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.offline.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          Icon(Icons.error_outline_rounded, size: 34, color: colors.offline),
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            style: AppTypography.caption(context),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(s.retry),
          ),
        ],
      ),
    );
  }
}
