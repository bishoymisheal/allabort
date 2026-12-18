import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/l10n/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../data/models/robot_device.dart';

/// Validates backend SlugField pattern `^[a-zA-Z0-9_-]+$`.
final RegExp deviceIdSlugRegex = RegExp(r'^[a-zA-Z0-9_-]+$');

/// Bottom sheet for registering a new robot via `POST /api/v1/devices/`.
class RegisterRobotSheet extends StatefulWidget {
  const RegisterRobotSheet({
    super.key,
    required this.onSubmit,
  });

  final Future<void> Function(RobotDeviceCreateInput input) onSubmit;

  @override
  State<RegisterRobotSheet> createState() => _RegisterRobotSheetState();
}

class _RegisterRobotSheetState extends State<RegisterRobotSheet> {
  final _formKey = GlobalKey<FormState>();
  final _deviceIdController = TextEditingController();
  final _nameController = TextEditingController();
  final _promptController = TextEditingController(
    text: PersonaPresets.defaultPrompt,
  );
  final _apiTokenController = TextEditingController();

  String _selectedVoice = VoicePresets.defaultVoice;
  double _volume = 80;
  String? _selectedPersonaKey = PersonaPresets.all.first.key;
  bool _submitting = false;
  String? _submitError;

  @override
  void dispose() {
    _deviceIdController.dispose();
    _nameController.dispose();
    _promptController.dispose();
    _apiTokenController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_formKey.currentState?.validate() != true) return;
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      await widget.onSubmit(
        RobotDeviceCreateInput(
          deviceId: _deviceIdController.text.trim(),
          name: _nameController.text.trim(),
          ttsVoice: _selectedVoice,
          volume: _volume.round(),
          systemPrompt: _promptController.text.trim().isEmpty
              ? PersonaPresets.defaultPrompt
              : _promptController.text.trim(),
          apiToken: _apiTokenController.text.trim().isEmpty
              ? null
              : _apiTokenController.text.trim(),
        ),
      );
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.oledCard),
        ),
        border: Border(top: BorderSide(color: colors.borderSubtle)),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.lg + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.borderSubtle,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(s.registerNewRobot, style: AppTypography.sectionHeader(context)),
              const SizedBox(height: 2),
              Text(s.createDeviceInBackend, style: AppTypography.caption(context)),
              const SizedBox(height: AppSpacing.md),

              // Device ID
              _FieldLabel(s.deviceIdLabel),
              Directionality(
                textDirection: TextDirection.ltr,
                child: TextFormField(
                  key: const Key('register_device_id_field'),
                  controller: _deviceIdController,
                  style: AppTypography.monoBody(context),
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(hintText: s.deviceIdHint),
                  validator: (val) {
                    final v = (val ?? '').trim();
                    if (v.isEmpty || !deviceIdSlugRegex.hasMatch(v)) {
                      return s.deviceIdValidation;
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              // Robot Name
              _FieldLabel(s.robotNameLabel),
              TextFormField(
                key: const Key('register_device_name_field'),
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(hintText: s.robotNameHint),
                validator: (val) {
                  if ((val ?? '').trim().isEmpty) return s.robotNameRequired;
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),

              // Voice dropdown
              _FieldLabel(s.voiceLabel),
              DropdownButtonFormField<String>(
                initialValue: _selectedVoice,
                isExpanded: true,
                dropdownColor: colors.bgElevated,
                items: VoicePresets.all
                    .map(
                      (v) => DropdownMenuItem<String>(
                        value: v.id,
                        child: Text(
                          v.label(isArabic: s.isArabic),
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.body(context),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedVoice = val);
                },
              ),
              const SizedBox(height: AppSpacing.sm),

              // Volume slider
              Row(
                children: [
                  Text(
                    '${s.volumeLabel} · ${_volume.round()}%',
                    style: AppTypography.caption(context),
                  ),
                ],
              ),
              Slider(
                value: _volume,
                min: 0,
                max: 100,
                divisions: 100,
                label: '${_volume.round()}%',
                onChanged: (val) => setState(() => _volume = val),
              ),

              // System prompt + quick persona chips
              _FieldLabel(s.systemPromptLabel),
              TextFormField(
                controller: _promptController,
                maxLines: 3,
                minLines: 2,
                decoration: InputDecoration(hintText: s.systemPromptHint),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: PersonaPresets.all.map((preset) {
                  final selected = _selectedPersonaKey == preset.key;
                  return ChoiceChip(
                    label: Text(preset.label(isArabic: s.isArabic)),
                    selected: selected,
                    onSelected: (_) {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _selectedPersonaKey = preset.key;
                        _promptController.text = preset.prompt;
                      });
                    },
                    selectedColor: colors.accentPrimary.withValues(alpha: 0.18),
                    backgroundColor: colors.bgElevated,
                    side: BorderSide(
                      color: selected
                          ? colors.accentPrimary
                          : colors.borderSubtle,
                    ),
                    labelStyle: AppTypography.caption(
                      context,
                      color: selected
                          ? colors.accentPrimary
                          : colors.textSecondary,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.sm),

              // API token optional
              _FieldLabel(s.apiTokenOptionalLabel),
              Directionality(
                textDirection: TextDirection.ltr,
                child: TextFormField(
                  controller: _apiTokenController,
                  style: AppTypography.monoBody(context),
                  decoration: InputDecoration(hintText: s.apiTokenHint),
                ),
              ),

              if (_submitError != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: colors.offline.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(
                      color: colors.offline.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    _submitError!,
                    style: AppTypography.caption(context, color: colors.offline),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),

              ElevatedButton(
                key: const Key('register_submit_button'),
                onPressed: _submitting ? null : _handleSubmit,
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(s.registerRobotCta),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: AppTypography.caption(context)),
    );
  }
}
