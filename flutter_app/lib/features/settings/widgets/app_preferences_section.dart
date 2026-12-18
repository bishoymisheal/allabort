import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/l10n/app_strings.dart';
import '../../../core/storage/app_preferences.dart';
import '../../../core/theme/app_tokens.dart';

/// Mobile App Preferences (Local Storage) section matching Page 06 blueprint.
class AppPreferencesSection extends StatefulWidget {
  const AppPreferencesSection({
    super.key,
    required this.prefs,
    required this.onSave,
  });

  final AppPreferencesState prefs;
  final Future<void> Function({
    required String baseUrl,
    required ThemeMode themeMode,
    required String localeCode,
    required bool autoReconnect,
  }) onSave;

  @override
  State<AppPreferencesSection> createState() => _AppPreferencesSectionState();
}

class _AppPreferencesSectionState extends State<AppPreferencesSection> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _urlController;
  late ThemeMode _themeMode;
  late String _localeCode;
  late bool _autoReconnect;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.prefs.normalizedBaseUrl);
    _themeMode = widget.prefs.themeMode;
    _localeCode = widget.prefs.localeCode;
    _autoReconnect = widget.prefs.autoReconnect;
  }

  @override
  void didUpdateWidget(covariant AppPreferencesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.prefs.normalizedBaseUrl != widget.prefs.normalizedBaseUrl &&
        _urlController.text == oldWidget.prefs.normalizedBaseUrl) {
      _urlController.text = widget.prefs.normalizedBaseUrl;
    }
    if (oldWidget.prefs.themeMode != widget.prefs.themeMode) {
      _themeMode = widget.prefs.themeMode;
    }
    if (oldWidget.prefs.localeCode != widget.prefs.localeCode) {
      _localeCode = widget.prefs.localeCode;
    }
    if (oldWidget.prefs.autoReconnect != widget.prefs.autoReconnect) {
      _autoReconnect = widget.prefs.autoReconnect;
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(
        baseUrl: _urlController.text.trim(),
        themeMode: _themeMode,
        localeCode: _localeCode,
        autoReconnect: _autoReconnect,
      );
      HapticFeedback.lightImpact();
      if (mounted) {
        final s = AppStrings.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.preferencesSaved)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.appPreferencesSection,
              style: AppTypography.sectionHeader(context),
            ),
            const SizedBox(height: AppSpacing.md),

            // Theme mode chips (Dark / Light / System)
            Text(s.themeLabel, style: AppTypography.caption(context)),
            const SizedBox(height: 8),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                _buildThemeChip(context, ThemeMode.dark, s.themeDark),
                _buildThemeChip(context, ThemeMode.light, s.themeLight),
                _buildThemeChip(context, ThemeMode.system, s.themeSystem),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // Language selector
            Text(s.languageLabel, style: AppTypography.caption(context)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: const Key('preferences_language_dropdown'),
              initialValue: _localeCode,
              isExpanded: true,
              dropdownColor: colors.bgElevated,
              items: const [
                DropdownMenuItem(value: 'en', child: Text('English (LTR)')),
                DropdownMenuItem(value: 'ar', child: Text('العربية (RTL)')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _localeCode = val);
              },
            ),
            const SizedBox(height: AppSpacing.md),

            // Server Base URL
            Text(s.serverUrlLabel, style: AppTypography.caption(context)),
            const SizedBox(height: 8),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextFormField(
                key: const Key('preferences_server_url_field'),
                controller: _urlController,
                keyboardType: TextInputType.url,
                style: AppTypography.monoBody(context),
                decoration: InputDecoration(hintText: s.serverUrlHint),
                validator: (val) {
                  final v = (val ?? '').trim();
                  final uri = Uri.tryParse(v);
                  if (uri == null ||
                      !(uri.scheme == 'http' || uri.scheme == 'https') ||
                      uri.host.isEmpty) {
                    return s.invalidServerUrl;
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            // Auto-reconnect switch
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.autoReconnectLabel,
                    style: AppTypography.cardTitle(context),
                  ),
                ),
                Switch(
                  key: const Key('preferences_auto_reconnect_switch'),
                  value: _autoReconnect,
                  onChanged: (val) => setState(() => _autoReconnect = val),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            ElevatedButton(
              key: const Key('save_preferences_button'),
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(s.savePreferences),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeChip(BuildContext context, ThemeMode mode, String label) {
    final colors = context.allabortColors;
    final selected = _themeMode == mode;
    return ChoiceChip(
      key: Key('theme_chip_${mode.name}'),
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        HapticFeedback.lightImpact();
        setState(() => _themeMode = mode);
      },
      selectedColor: colors.accentPrimary.withValues(alpha: 0.16),
      backgroundColor: colors.bgElevated,
      side: BorderSide(
        color: selected ? colors.accentPrimary : colors.borderSubtle,
      ),
      labelStyle: AppTypography.caption(
        context,
        color: selected ? colors.accentPrimary : colors.textSecondary,
      ),
    );
  }
}
