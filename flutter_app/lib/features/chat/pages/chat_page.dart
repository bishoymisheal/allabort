import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/l10n/app_strings.dart';
import '../../../core/storage/app_preferences.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/robot_top_status_bar.dart';
import '../../../data/models/robot_device.dart';
import '../controllers/chat_controller.dart';
import '../widgets/chat_message_bubble.dart';

/// Page 3 — AI Voice Chat & Simulation (`ChatPage`, FE2).
class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({
    super.key,
    required this.onOpenSettings,
    required this.onOpenDevicesFleet,
  });

  final VoidCallback onOpenSettings;
  final VoidCallback onOpenDevicesFleet;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();

  bool _speakOnlyMode = false;
  String _selectedTtsVoice = VoicePresets.defaultVoice;

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _handleSend([String? retryText]) async {
    final text = (retryText ?? _textController.text).trim();
    if (text.isEmpty) return;

    final s = AppStrings.of(context);
    final speakOnly = _speakOnlyMode;
    final voice = _selectedTtsVoice;
    if (retryText == null) {
      _textController.clear();
    }
    HapticFeedback.lightImpact();

    try {
      await ref.read(chatControllerProvider.notifier).sendMessage(
            text: text,
            speakOnly: speakOnly,
            voice: voice,
          );
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      // Restore text if composer is empty so user never loses input
      if (_textController.text.trim().isEmpty) {
        _textController.text = text;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          action: SnackBarAction(
            label: s.retry,
            onPressed: () => _handleSend(text),
          ),
        ),
      );
    }
  }

  Future<void> _confirmAndClear() async {
    final s = AppStrings.of(context);
    final colors = context.allabortColors;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(color: colors.borderSubtle),
        ),
        title: Text(s.clearChatTitle, style: AppTypography.sectionHeader(ctx)),
        content: Text(
          s.clearChatBody,
          style: AppTypography.body(ctx, color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            key: const Key('confirm_clear_chat_button'),
            style: FilledButton.styleFrom(backgroundColor: colors.offline),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.clearAction),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      final res =
          await ref.read(chatControllerProvider.notifier).clearHistory();
      HapticFeedback.mediumImpact();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.clearedChatToast(res.deleted, res.filesRemoved ?? 0),
            ),
          ),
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

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final state = ref.watch(chatControllerProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RobotTopStatusBar(
                    onOpenSettings: widget.onOpenSettings,
                    onOpenDevicesFleet: widget.onOpenDevicesFleet,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    s.voiceChatTitle,
                    style: AppTypography.displayTitle(context),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    s.voiceChatSubtitle,
                    style: AppTypography.caption(context),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Filter & Clear pills row
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FilterPill(
                          key: const Key('chat_filter_all'),
                          label: s.all,
                          selected: state.filter == ChatSenderFilter.all,
                          onTap: () => ref
                              .read(chatControllerProvider.notifier)
                              .setFilter(ChatSenderFilter.all),
                        ),
                        const SizedBox(width: 6),
                        _FilterPill(
                          key: const Key('chat_filter_voice_ai'),
                          label: s.filterVoiceAi,
                          selected: state.filter == ChatSenderFilter.voiceAi,
                          onTap: () => ref
                              .read(chatControllerProvider.notifier)
                              .setFilter(ChatSenderFilter.voiceAi),
                        ),
                        const SizedBox(width: 6),
                        _FilterPill(
                          key: const Key('chat_filter_remote_tts'),
                          label: s.filterRemoteTts,
                          selected: state.filter == ChatSenderFilter.remoteTts,
                          onTap: () => ref
                              .read(chatControllerProvider.notifier)
                              .setFilter(ChatSenderFilter.remoteTts),
                        ),
                        if (prefs.activeDeviceId != null) ...[
                          const SizedBox(width: 6),
                          InkWell(
                            key: const Key('chat_clear_button'),
                            onTap: _confirmAndClear,
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: colors.offline.withValues(alpha: 0.12),
                                borderRadius:
                                    BorderRadius.circular(AppRadii.pill),
                                border: Border.all(
                                  color: colors.offline.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Text(
                                s.clearAction,
                                style: AppTypography.caption(
                                  context,
                                  color: colors.offline,
                                ).copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Message feed
            Expanded(
              child: prefs.activeDeviceId == null
                  ? _NoDevicePlaceholder(onOpenFleet: widget.onOpenDevicesFleet)
                  : _buildMessageFeed(context, s, prefs.activeDeviceId!, state),
            ),

            // Optional TTS mode voice selector card + Dual-mode composer
            if (prefs.activeDeviceId != null)
              _buildComposerArea(context, s, state),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageFeed(
    BuildContext context,
    AppStrings s,
    String activeDeviceId,
    ChatState state,
  ) {
    final colors = context.allabortColors;
    final items = state.filteredMessages;

    if (state.isLoading && state.messages.isEmpty) {
      return Center(
        child: CircularProgressIndicator(color: colors.accentPrimary),
      );
    }

    if (state.errorMessage != null && state.messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 36, color: colors.offline),
              const SizedBox(height: AppSpacing.sm),
              Text(
                state.errorMessage!,
                style: AppTypography.caption(context),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: () => ref
                    .read(chatControllerProvider.notifier)
                    .loadForDevice(activeDeviceId, preserveFilter: true),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(s.retry),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: colors.accentPrimary,
      backgroundColor: colors.bgSurface,
      onRefresh: () => ref
          .read(chatControllerProvider.notifier)
          .loadForDevice(activeDeviceId, preserveFilter: true),
      child: ListView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        children: [
          if (state.hasMore)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: OutlinedButton(
                onPressed: state.isLoadingMore
                    ? null
                    : () => ref
                        .read(chatControllerProvider.notifier)
                        .loadOlderMessages(),
                child: state.isLoadingMore
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(s.loadOlderMessages),
              ),
            ),
          if (items.isEmpty && !state.showPipelineIndicator)
            Container(
              margin: const EdgeInsets.only(top: AppSpacing.xl),
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(
                color: colors.bgSurface,
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: colors.borderSubtle),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.graphic_eq_rounded,
                    size: 40,
                    color: colors.textMuted,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    s.noMessagesTitle,
                    style: AppTypography.cardTitle(context),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.noMessagesBody,
                    style: AppTypography.caption(context),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          for (final msg in items) ...[
            ChatMessageBubble(
              key: ValueKey('chat_msg_${msg.id}'),
              message: msg,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (state.showPipelineIndicator)
            _PipelineIndicatorCard(pipelineState: state.pipelineState),
        ],
      ),
    );
  }

  Widget _buildComposerArea(
    BuildContext context,
    AppStrings s,
    ChatState state,
  ) {
    final colors = context.allabortColors;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        border: Border(top: BorderSide(color: colors.borderSubtle)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_speakOnlyMode) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              decoration: BoxDecoration(
                color: colors.bgPrimary,
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: colors.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.ttsModeTitle, style: AppTypography.cardTitle(context)),
                  const SizedBox(height: 2),
                  Text(s.ttsModeSubtitle, style: AppTypography.caption(context)),
                  const SizedBox(height: AppSpacing.xs),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedTtsVoice,
                    isExpanded: true,
                    dropdownColor: colors.bgElevated,
                    items: VoicePresets.all
                        .map(
                          (v) => DropdownMenuItem<String>(
                            value: v.id,
                            child: Text(
                              v.id,
                              style: AppTypography.monoBody(context),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedTtsVoice = val);
                    },
                  ),
                ],
              ),
            ),
          ],

          // Mode toggle: Ask AI | Speak only
          Row(
            children: [
              _ModeTab(
                key: const Key('composer_mode_ask_ai'),
                label: s.askAiMode,
                selected: !_speakOnlyMode,
                onTap: () => setState(() => _speakOnlyMode = false),
              ),
              const SizedBox(width: AppSpacing.sm),
              _ModeTab(
                key: const Key('composer_mode_speak_only'),
                label: s.speakOnlyMode,
                selected: _speakOnlyMode,
                onTap: () => setState(() => _speakOnlyMode = true),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),

          // Input + Send/Speak button
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('chat_composer_input'),
                  controller: _textController,
                  enabled: !state.isSending,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _handleSend(),
                  decoration: InputDecoration(
                    hintText: _speakOnlyMode
                        ? s.messageHintSpeakOnly
                        : s.messageHintAskAi,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              SizedBox(
                height: 48,
                child: FilledButton(
                  key: const Key('chat_composer_send_button'),
                  onPressed: state.isSending ? null : () => _handleSend(),
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accentPrimary,
                    foregroundColor: const Color(0xFF04131B),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  child: state.isSending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          _speakOnlyMode ? s.speakAction : s.sendAction,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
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
          color: selected
              ? colors.accentPrimary.withValues(alpha: 0.16)
              : colors.bgSurface,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(
            color: selected ? colors.accentPrimary : colors.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.caption(
            context,
            color: selected ? colors.accentPrimary : colors.textSecondary,
          ).copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Text(
          label,
          style: AppTypography.caption(
            context,
            color: selected ? colors.accentPrimary : colors.textSecondary,
          ).copyWith(fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
        ),
      ),
    );
  }
}

class _PipelineIndicatorCard extends StatelessWidget {
  const _PipelineIndicatorCard({required this.pipelineState});

  final String pipelineState;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    final badgeColor = switch (pipelineState.toLowerCase()) {
      'listening' => AppColors.stateListening,
      'speaking' => AppColors.stateSpeaking,
      _ => AppColors.stateThinking,
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: badgeColor,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              s.pipelineStateTitle(pipelineState),
              style: AppTypography.cardTitle(context),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
            child: Text(
              pipelineState.toUpperCase(),
              style: AppTypography.monoBadge(context, color: badgeColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoDevicePlaceholder extends StatelessWidget {
  const _NoDevicePlaceholder({required this.onOpenFleet});

  final VoidCallback onOpenFleet;

  @override
  Widget build(BuildContext context) {
    final colors = context.allabortColors;
    final s = AppStrings.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.smart_toy_outlined, size: 42, color: colors.textMuted),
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
              onPressed: onOpenFleet,
              child: Text(s.openDevicesList),
            ),
          ],
        ),
      ),
    );
  }
}
