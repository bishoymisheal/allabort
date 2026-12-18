import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/l10n/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../data/models/health_status.dart';

/// Server Connection Bar matching Page 01 of ALLABORT_UIUX_Blueprint_AR_v1.pdf.
class ServerConnectionCard extends StatelessWidget {
  const ServerConnectionCard({
    super.key,
    required this.baseUrl,
    required this.healthStatus,
    required this.isChecking,
    required this.healthError,
    required this.onTestConnection,
    required this.onEditUrl,
  });

  final String baseUrl;
  final HealthStatus? healthStatus;
  final bool isChecking;
  final String? healthError;
  final VoidCallback onTestConnection;
  final ValueChanged<String> onEditUrl;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);

    final (badgeText, badgeColor) = _resolveBadge(s, colors);
    final statusDetail = _resolveDetail(s);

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
                  s.serverConnection,
                  style: AppTypography.cardTitle(context),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(
                    color: badgeColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  badgeText,
                  style: AppTypography.caption(context, color: badgeColor)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          InkWell(
            onTap: () => _openEditUrlDialog(context, s),
            borderRadius: BorderRadius.circular(AppRadii.control),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: colors.bgPrimary,
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: colors.borderSubtle),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        baseUrl,
                        style: AppTypography.monoBody(context),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    Icons.edit_rounded,
                    size: 16,
                    color: colors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  statusDetail,
                  style: AppTypography.caption(
                    context,
                    color: healthError != null
                        ? colors.offline
                        : colors.textSecondary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                height: 40,
                child: OutlinedButton(
                  onPressed: isChecking
                      ? null
                      : () {
                          HapticFeedback.lightImpact();
                          onTestConnection();
                        },
                  style: OutlinedButton.styleFrom(
                    backgroundColor: colors.accentPrimary.withValues(alpha: 0.10),
                    foregroundColor: colors.accentPrimary,
                    side: BorderSide(
                      color: colors.accentPrimary.withValues(alpha: 0.35),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    minimumSize: const Size(76, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                  ),
                  child: isChecking
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.accentPrimary,
                          ),
                        )
                      : Text(
                          s.test,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  (String, Color) _resolveBadge(AppStrings s, AllabortColors colors) {
    if (isChecking) return (s.testing, colors.accentPrimary);
    if (healthStatus != null) {
      return healthStatus!.isHealthy
          ? (s.healthy, AppColors.online)
          : (s.degraded, AppColors.warning);
    }
    if (healthError != null) return (s.offline, colors.offline);
    return (s.notChecked, colors.textMuted);
  }

  String _resolveDetail(AppStrings s) {
    if (isChecking) return s.testing;
    if (healthStatus != null) {
      return 'DB ${healthStatus!.database} · ${healthStatus!.channelLayer}';
    }
    if (healthError != null) return healthError!;
    return s.serverOfflineHint;
  }

  Future<void> _openEditUrlDialog(BuildContext context, AppStrings s) async {
    final controller = TextEditingController(text: baseUrl);
    final formKey = GlobalKey<FormState>();
    final colors = context.allabortColors;

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(color: colors.borderSubtle),
        ),
        title: Text(s.editServerUrl, style: AppTypography.sectionHeader(ctx)),
        content: Form(
          key: formKey,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: TextFormField(
              controller: controller,
              keyboardType: TextInputType.url,
              autofocus: true,
              style: AppTypography.monoBody(ctx),
              decoration: InputDecoration(
                hintText: s.serverUrlHint,
              ),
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
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                Navigator.of(ctx).pop(controller.text.trim());
              }
            },
            child: Text(s.save),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      onEditUrl(result);
    }
  }
}
