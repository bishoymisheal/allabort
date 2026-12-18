import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/l10n/app_strings.dart';
import '../../../core/storage/app_preferences.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/robot_top_status_bar.dart';
import '../../../data/models/robot_event.dart';
import '../controllers/events_controller.dart';
import '../widgets/event_log_row.dart';
import '../widgets/purge_events_sheet.dart';

/// Page 5 — Event Telemetry & Diagnostics (`EventsPage`, FE4).
class EventsPage extends ConsumerStatefulWidget {
  const EventsPage({
    super.key,
    required this.onOpenSettings,
    required this.onOpenDevicesFleet,
  });

  final VoidCallback onOpenSettings;
  final VoidCallback onOpenDevicesFleet;

  @override
  ConsumerState<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends ConsumerState<EventsPage> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _openLogEventDialog() async {
    final s = AppStrings.of(context);
    final colors = context.allabortColors;
    final formKey = GlobalKey<FormState>();
    final messageCtrl = TextEditingController();
    final metaCtrl = TextEditingController();
    String selectedType = RobotEventTypes.buttonPressed;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: colors.bgSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.card),
            side: BorderSide(color: colors.borderSubtle),
          ),
          title: Text(
            s.logCustomEventTitle,
            style: AppTypography.sectionHeader(ctx),
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.eventTypeLabel, style: AppTypography.caption(ctx)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: selectedType,
                    isExpanded: true,
                    dropdownColor: colors.bgElevated,
                    items: RobotEventTypes.all
                        .map(
                          (t) => DropdownMenuItem(
                            value: t,
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                t,
                                style: AppTypography.monoBody(ctx),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => selectedType = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(s.eventMessageLabel, style: AppTypography.caption(ctx)),
                  const SizedBox(height: 6),
                  TextFormField(
                    key: const Key('log_event_message_field'),
                    controller: messageCtrl,
                    decoration: InputDecoration(hintText: s.eventMessageHint),
                    validator: (val) => (val ?? '').trim().isEmpty
                        ? s.eventMessageHint
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Text(s.eventMetadataLabel, style: AppTypography.caption(ctx)),
                  const SizedBox(height: 6),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: TextFormField(
                      controller: metaCtrl,
                      maxLines: 2,
                      style: AppTypography.monoBody(ctx),
                      decoration: const InputDecoration(
                        hintText: '{"qa_check": true}',
                      ),
                      validator: (val) {
                        final raw = (val ?? '').trim();
                        if (raw.isEmpty) return null;
                        try {
                          final decoded = jsonDecode(raw);
                          if (decoded is! Map) return s.invalidJsonError;
                          return null;
                        } catch (_) {
                          return s.invalidJsonError;
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(s.cancel),
            ),
            FilledButton(
              key: const Key('submit_log_event_button'),
              onPressed: () {
                if (formKey.currentState?.validate() == true) {
                  Navigator.of(ctx).pop(true);
                }
              },
              child: Text(s.save),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    Map<String, dynamic> parsedMeta = const {};
    if (metaCtrl.text.trim().isNotEmpty) {
      final raw = jsonDecode(metaCtrl.text.trim()) as Map;
      parsedMeta = raw.map((k, v) => MapEntry(k.toString(), v));
    }

    try {
      await ref.read(eventsControllerProvider.notifier).logDiagnosticEvent(
            eventType: selectedType,
            message: messageCtrl.text.trim(),
            metadata: parsedMeta,
          );
      HapticFeedback.lightImpact();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _openPurgeSheet() async {
    final s = AppStrings.of(context);
    int purgedCount = 0;

    final didPurge = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PurgeEventsSheet(
        onConfirmPurge: ({eventType, before}) async {
          final res = await ref
              .read(eventsControllerProvider.notifier)
              .purgeEvents(eventType: eventType, before: before);
          purgedCount = res.deleted;
        },
      ),
    );

    if (didPurge == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.purgedEventsToast(purgedCount))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final state = ref.watch(eventsControllerProvider);
    final visible = state.visibleEvents;

    // Auto-scroll when Live Tail is ON and a new WebSocket event arrives
    ref.listen<int>(
      eventsControllerProvider.select((st) => st.liveArrivalCount),
      (prev, next) {
        if (state.liveTail && next != prev) {
          _scrollToTop();
        }
      },
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                color: colors.accentPrimary,
                backgroundColor: colors.bgSurface,
                onRefresh: () => ref
                    .read(eventsControllerProvider.notifier)
                    .loadForDevice(
                      prefs.activeDeviceId,
                      preserveFilters: true,
                      keepExistingOnRefresh: true,
                    ),
                child: ListView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  children: [
                    RobotTopStatusBar(
                      onOpenSettings: widget.onOpenSettings,
                      onOpenDevicesFleet: widget.onOpenDevicesFleet,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      s.eventsTitle,
                      style: AppTypography.displayTitle(context),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.eventsSubtitle,
                      style: AppTypography.caption(context),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Live Tail Switch Banner
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colors.bgSurface,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        border: Border.all(color: colors.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.liveTailTitle,
                                  style: AppTypography.cardTitle(context),
                                ),
                                Text(
                                  s.liveTailSubtitle,
                                  style: AppTypography.caption(context),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            key: const Key('events_live_tail_switch'),
                            value: state.liveTail,
                            onChanged: (v) => ref
                                .read(eventsControllerProvider.notifier)
                                .setLiveTail(v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Event Type Filter Chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _EventTypeChip(
                            key: const Key('event_filter_all'),
                            label: s.all,
                            selected: state.typeFilter == null,
                            accent: colors.accentPrimary,
                            onTap: () => ref
                                .read(eventsControllerProvider.notifier)
                                .setTypeFilter(null),
                          ),
                          for (final et in RobotEventTypes.all) ...[
                            const SizedBox(width: 6),
                            _EventTypeChip(
                              key: Key('event_filter_$et'),
                              label: et,
                              selected: state.typeFilter == et,
                              accent: EventLogRow.colorForType(et, colors),
                              onTap: () => ref
                                  .read(eventsControllerProvider.notifier)
                                  .setTypeFilter(et),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    if (prefs.activeDeviceId == null)
                      _EventsPlaceholder(
                        icon: Icons.smart_toy_outlined,
                        title: s.noActiveDeviceTitle,
                        body: s.noActiveDeviceBody,
                        actionLabel: s.openDevicesList,
                        onAction: widget.onOpenDevicesFleet,
                      )
                    else if (state.isLoading && state.events.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xxl,
                        ),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: colors.accentPrimary,
                          ),
                        ),
                      )
                    else if (state.errorMessage != null && state.events.isEmpty)
                      _EventsPlaceholder(
                        icon: Icons.cloud_off_rounded,
                        iconColor: colors.offline,
                        title: s.serverUnreachable,
                        body: state.errorMessage!,
                        actionLabel: s.retry,
                        onAction: () => ref
                            .read(eventsControllerProvider.notifier)
                            .loadForDevice(
                              prefs.activeDeviceId,
                              preserveFilters: true,
                            ),
                      )
                    else if (visible.isEmpty)
                      _EventsPlaceholder(
                        icon: Icons.sensors_rounded,
                        title: s.noEventsTitle,
                        body: s.noEventsBody,
                      )
                    else ...[
                      for (final ev in visible) ...[
                        EventLogRow(
                          key: ValueKey('ev_${ev.id}'),
                          event: ev,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      if (state.hasMore)
                        OutlinedButton(
                          onPressed: state.isLoadingMore
                              ? null
                              : () => ref
                                  .read(eventsControllerProvider.notifier)
                                  .loadMore(),
                          child: state.isLoadingMore
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(s.loadMore),
                        ),
                    ],
                  ],
                ),
              ),
            ),

            // Bottom Diagnostic Actions: Log event + Purge logs
            if (prefs.activeDeviceId != null)
              Container(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: colors.bgPrimary,
                  border: Border(top: BorderSide(color: colors.borderSubtle)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('open_log_event_button'),
                        onPressed: _openLogEventDialog,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          backgroundColor: colors.bgElevated,
                        ),
                        child: Text(s.logEventAction),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('open_purge_logs_button'),
                        onPressed: _openPurgeSheet,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          foregroundColor: colors.offline,
                          backgroundColor:
                              colors.offline.withValues(alpha: 0.12),
                          side: BorderSide(
                            color: colors.offline.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(s.purgeLogsAction),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _EventTypeChip extends StatelessWidget {
  const _EventTypeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.16) : colors.bgSurface,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(
            color: selected ? accent : colors.borderSubtle,
          ),
        ),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            label,
            style: AppTypography.monoBadge(
              context,
              color: selected ? accent : colors.textSecondary,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

class _EventsPlaceholder extends StatelessWidget {
  const _EventsPlaceholder({
    required this.icon,
    required this.title,
    required this.body,
    this.iconColor,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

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
          Icon(icon, size: 38, color: iconColor ?? colors.textMuted),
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
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
