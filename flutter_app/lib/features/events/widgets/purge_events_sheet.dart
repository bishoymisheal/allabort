import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../app/l10n/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../data/models/robot_event.dart';

enum PurgeScopeMode { all, byType, olderThan }

/// Scoped Purge Logs bottom sheet matching Blueprint Page 08 right mockup.
class PurgeEventsSheet extends StatefulWidget {
  const PurgeEventsSheet({
    super.key,
    required this.onConfirmPurge,
  });

  final Future<void> Function({String? eventType, DateTime? before})
      onConfirmPurge;

  @override
  State<PurgeEventsSheet> createState() => _PurgeEventsSheetState();
}

class _PurgeEventsSheetState extends State<PurgeEventsSheet> {
  PurgeScopeMode _mode = PurgeScopeMode.byType;
  String _selectedType = RobotEventTypes.error;
  late DateTime _cutoffDateTime;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _cutoffDateTime = DateTime.now().subtract(const Duration(hours: 1));
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _cutoffDateTime,
      firstDate: DateTime(2024),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_cutoffDateTime),
    );
    if (time == null || !mounted) return;
    setState(() {
      _cutoffDateTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _mode = PurgeScopeMode.olderThan;
    });
  }

  Future<void> _reviewAndConfirm() async {
    final s = AppStrings.of(context);
    final colors = context.allabortColors;

    final scopeSummary = switch (_mode) {
      PurgeScopeMode.all => s.purgeAllTitle,
      PurgeScopeMode.byType => '${s.purgeByTypeTitle}: $_selectedType',
      PurgeScopeMode.olderThan =>
        '${s.purgeOlderThanTitle}: ${DateFormat('dd MMM yyyy · HH:mm').format(_cutoffDateTime)}',
    };

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(color: colors.borderSubtle),
        ),
        title: Text(
          s.confirmPurgeTitle,
          style: AppTypography.sectionHeader(ctx),
        ),
        content: Text(
          scopeSummary,
          style: AppTypography.body(ctx, color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            key: const Key('confirm_purge_dialog_button'),
            style: FilledButton.styleFrom(backgroundColor: colors.offline),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.delete),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _submitting = true);
    try {
      await widget.onConfirmPurge(
        eventType: _mode == PurgeScopeMode.byType ? _selectedType : null,
        before: _mode == PurgeScopeMode.olderThan ? _cutoffDateTime : null,
      );
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final formattedCutoff =
        DateFormat('dd MMM yyyy · HH:mm').format(_cutoffDateTime);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.oledCard),
        ),
        border: Border(top: BorderSide(color: colors.borderSubtle)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
            Text(
              s.purgeEventLogsTitle,
              style: AppTypography.sectionHeader(context),
            ),
            const SizedBox(height: 2),
            Text(s.purgeChooseScope, style: AppTypography.caption(context)),
            const SizedBox(height: AppSpacing.md),

            // 1. Clear all events option
            _ScopeCard(
              key: const Key('purge_scope_all'),
              selected: _mode == PurgeScopeMode.all,
              onTap: () => setState(() => _mode = PurgeScopeMode.all),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.purgeAllTitle, style: AppTypography.cardTitle(context)),
                  const SizedBox(height: 2),
                  Text(
                    s.purgeAllSubtitle,
                    style: AppTypography.caption(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            // 2. Selected event type option
            _ScopeCard(
              key: const Key('purge_scope_type'),
              selected: _mode == PurgeScopeMode.byType,
              onTap: () => setState(() => _mode = PurgeScopeMode.byType),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.purgeByTypeTitle,
                    style: AppTypography.cardTitle(context),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedType,
                    isExpanded: true,
                    dropdownColor: colors.bgElevated,
                    items: RobotEventTypes.all
                        .map(
                          (t) => DropdownMenuItem<String>(
                            value: t,
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                t,
                                style: AppTypography.monoBody(context),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _selectedType = val;
                          _mode = PurgeScopeMode.byType;
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            // 3. Older than cutoff option
            _ScopeCard(
              key: const Key('purge_scope_older_than'),
              selected: _mode == PurgeScopeMode.olderThan,
              onTap: () => setState(() => _mode = PurgeScopeMode.olderThan),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.purgeOlderThanTitle,
                    style: AppTypography.cardTitle(context),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _pickDateTime,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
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
                                formattedCutoff,
                                style: AppTypography.monoBody(context),
                              ),
                            ),
                          ),
                          Icon(
                            Icons.arrow_drop_down_rounded,
                            color: colors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Review & confirm button
            OutlinedButton(
              key: const Key('purge_review_confirm_button'),
              onPressed: _submitting ? null : _reviewAndConfirm,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                foregroundColor: colors.offline,
                backgroundColor: colors.offline.withValues(alpha: 0.14),
                side: BorderSide(color: colors.offline.withValues(alpha: 0.45)),
              ),
              child: _submitting
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.offline,
                      ),
                    )
                  : Text(
                      s.reviewAndConfirm,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
            ),
            const SizedBox(height: AppSpacing.xs),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                backgroundColor: colors.bgElevated,
              ),
              child: Text(s.cancel),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScopeCard extends StatelessWidget {
  const _ScopeCard({
    super.key,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.bgPrimary.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(
            color: selected ? colors.accentPrimary : colors.borderSubtle,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: child,
      ),
    );
  }
}
