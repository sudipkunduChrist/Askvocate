import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/app_backdrop.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/app_text_field.dart';
import '../application/find_lawyers_controller.dart';
import '../data/lawyer_discovery_repository.dart';
import '../data/search_collections_repository.dart';
import '../domain/lawyer_models.dart';

/// Client lawyer matching as a chat session: describe the case, answer an
/// optional clarifying question, and browse AI-recommended advocates. Every
/// search is stored in Search History and can be reopened as a chat.
class FindLawyersScreen extends ConsumerStatefulWidget {
  const FindLawyersScreen({super.key, this.initialQuery, this.historyId});

  /// Prefilled case description for a new chat (from the Home search bar).
  final String? initialQuery;

  /// Stored search-history entry to reopen as a chat session.
  final String? historyId;

  @override
  ConsumerState<FindLawyersScreen> createState() => _FindLawyersScreenState();
}

class _FindLawyersScreenState extends ConsumerState<FindLawyersScreen> {
  late final TextEditingController _descriptionController =
      TextEditingController(text: widget.initialQuery ?? '');
  final _answerController = TextEditingController();
  final _scrollController = ScrollController();
  late final FindLawyersController _chat;

  String? _answerError;
  String? _activeClarification;
  bool _restoring = false;
  bool _restored = false;
  String? _restoreError;

  @override
  void initState() {
    super.initState();
    _chat = FindLawyersController(
      repository: ref.read(lawyerDiscoveryRepositoryProvider),
      onMatchRecorded: () {
        if (!mounted) return;
        ref.invalidate(searchHistoryProvider);
      },
    );
    _chat.addListener(_onChatChanged);
    if (widget.historyId != null && widget.historyId!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreFromHistory());
    }
  }

  @override
  void didUpdateWidget(covariant FindLawyersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldId = oldWidget.historyId?.trim() ?? '';
    final newId = widget.historyId?.trim() ?? '';
    if (newId != oldId) {
      _chat.reset();
      _descriptionController.clear();
      _answerController.clear();
      _answerError = null;
      _activeClarification = null;
      _restored = false;
      _restoring = false;
      _restoreError = null;
      if (newId.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _restoreFromHistory());
      }
    } else if ((widget.initialQuery ?? '') != (oldWidget.initialQuery ?? '') &&
        _descriptionController.text.isEmpty) {
      _descriptionController.text = widget.initialQuery ?? '';
    }
  }

  @override
  void dispose() {
    _chat
      ..removeListener(_onChatChanged)
      ..dispose();
    _descriptionController.dispose();
    _answerController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onChatChanged() {
    final question = _chat.state.clarificationQuestion;
    if (question != _activeClarification) {
      _activeClarification = question;
      if (question != null) {
        _answerController.clear();
        _answerError = null;
      }
    }
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  void _scrollToBottom() {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (!position.hasContentDimensions) return;
    _scrollController.animateTo(
      position.maxScrollExtent,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  Future<void> _restoreFromHistory() async {
    final id = widget.historyId;
    if (id == null || id.trim().isEmpty || _restored || _restoring) return;
    setState(() {
      _restoring = true;
      _restoreError = null;
    });
    try {
      final entries = await ref.read(searchHistoryProvider.future);
      if (!mounted) return;
      SearchHistoryEntry? entry;
      for (final item in entries) {
        if (item.id == id) {
          entry = item;
          break;
        }
      }
      if (entry == null) {
        setState(() {
          _restoring = false;
          _restored = true;
          _restoreError = 'This chat is no longer in your search history.';
        });
        return;
      }
      _chat.restoreSession(entry);
      setState(() {
        _restoring = false;
        _restored = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _restoring = false;
        _restoreError = error is ApiException
            ? error.message
            : 'Couldn’t open this chat. Please try again.';
      });
    }
  }

  void _retryRestore() {
    setState(() {
      _restored = false;
      _restoreError = null;
    });
    _restoreFromHistory();
  }

  void _submitDescription() {
    if (_chat.state.loading) return;
    _chat.search(_descriptionController.text);
    if (_chat.state.inputError == null) {
      _descriptionController.clear();
      FocusScope.of(context).unfocus();
    }
  }

  void _submitClarification() {
    if (_chat.state.loading) return;
    _chat.submitClarification(_answerController.text);
    if (_chat.state.inputError != null) {
      setState(() => _answerError = _chat.state.inputError);
      return;
    }
    _answerError = null;
    _answerController.clear();
    FocusScope.of(context).unfocus();
  }

  void _clearInputError() {
    if (_chat.state.inputError != null) _chat.clearInputError();
  }

  void _startNewChat() {
    _chat.reset();
    _descriptionController.clear();
    _answerController.clear();
    _answerError = null;
    _activeClarification = null;
    if (_restoreError != null) setState(() => _restoreError = null);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  Future<void> _showPreviousChats() async {
    final selected = await showModalBottomSheet<SearchHistoryEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _PreviousChatsSheet(
        onOpenHistory: () {
          Navigator.of(sheetContext).pop();
          context.push(AppRoutes.searchHistory);
        },
      ),
    );
    if (selected == null || !mounted) return;
    context.pushReplacement(AppRoutes.findLawyersFor(historyId: selected.id));
  }

  @override
  Widget build(BuildContext context) {
    final state = _chat.state;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: _goBack,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Find Your Lawyer'),
        actions: [
          IconButton(
            tooltip: 'New chat',
            onPressed: _startNewChat,
            icon: const Icon(Icons.add_comment_outlined),
          ),
          IconButton(
            tooltip: 'Previous chats',
            onPressed: _showPreviousChats,
            icon: const Icon(Icons.history_rounded),
          ),
        ],
      ),
      body: AppBackdrop(
        child: SafeArea(
          top: false,
          child: _restoring
              ? const AppLoader(message: 'Opening chat…')
              : _restoreError != null
                  ? AppErrorState(
                      title: 'Couldn’t open chat',
                      message: _restoreError!,
                      onRetry: _retryRestore,
                    )
                  : Column(
                      children: [
                        Expanded(
                          child: state.isEmpty
                              ? const _EmptyChat()
                              : _ChatList(
                                  state: state,
                                  scrollController: _scrollController,
                                  answerController: _answerController,
                                  answerError: _answerError,
                                  onAnswerChanged: () {
                                    if (_answerError != null) {
                                      setState(() => _answerError = null);
                                    }
                                    _clearInputError();
                                  },
                                  onSubmitClarification: _submitClarification,
                                  onRetry: _chat.retry,
                                ),
                        ),
                        _Composer(
                          controller: _descriptionController,
                          loading: state.loading,
                          errorText: state.clarificationQuestion == null
                              ? state.inputError
                              : null,
                          onChanged: (_) => _clearInputError(),
                          onSend: _submitDescription,
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat();

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.forum_outlined,
                size: 30,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Describe your legal issue',
              textAlign: TextAlign.center,
              style: context.text.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Tell us what happened in plain language. Askvocate’s AI matches '
              'your case with verified advocates and asks a quick follow-up '
              'when it needs one more detail.',
              textAlign: TextAlign.center,
              style: context.text.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const _PrivacyStrip(),
          ],
        ),
      ),
    );
  }
}

class _ChatList extends StatelessWidget {
  const _ChatList({
    required this.state,
    required this.scrollController,
    required this.answerController,
    required this.answerError,
    required this.onAnswerChanged,
    required this.onSubmitClarification,
    required this.onRetry,
  });

  final FindLawyersState state;
  final ScrollController scrollController;
  final TextEditingController answerController;
  final String? answerError;
  final VoidCallback onAnswerChanged;
  final VoidCallback onSubmitClarification;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final items = state.items;
    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        AppSpacing.lg,
      ),
      children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: _buildItem(
              context,
              items[i],
              isLast: i == items.length - 1,
            ),
          ),
        if (state.loading) const _TypingBubble(),
      ],
    );
  }

  Widget _buildItem(
    BuildContext context,
    FindLawyersChatItem item, {
    required bool isLast,
  }) {
    return switch (item) {
      UserChatItem(:final text) => _UserBubble(text: text),
      AssistantResultItem(:final result) => _AssistantBubble(
          child: _ResultsSection(result: result),
        ),
      AssistantClarificationItem(:final question) => _ClarificationBubble(
          question: question,
          active: state.clarificationQuestion != null && isLast,
          controller: answerController,
          errorText: answerError ??
              (state.clarificationQuestion != null ? state.inputError : null),
          onChanged: onAnswerChanged,
          onSubmit: onSubmitClarification,
        ),
      AssistantErrorItem(:final message) => _AssistantBubble(
          child: _ErrorBubble(
            message: message,
            onRetry: state.loading ? null : onRetry,
          ),
        ),
    };
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm + 2,
          ),
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(AppRadius.lg),
              topRight: Radius.circular(AppRadius.lg),
              bottomLeft: Radius.circular(AppRadius.lg),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: Text(
            text,
            style: context.text.bodyMedium?.copyWith(
              color: scheme.onPrimary,
              height: 1.4,
            ),
          ),
        ),
      ),
    );
  }
}

class _AssistantBubble extends StatelessWidget {
  const _AssistantBubble({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.9,
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(AppRadius.lg),
              topRight: Radius.circular(AppRadius.lg),
              bottomRight: Radius.circular(AppRadius.lg),
              bottomLeft: Radius.circular(4),
            ),
            border: Border.all(color: scheme.outline),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return _AssistantBubble(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            'Finding the best advocates...',
            style: context.text.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.loading,
    required this.errorText,
    required this.onChanged,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool loading;
  final String? errorText;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final theme = Theme.of(context);
    // Compact composer field: smaller vertical padding keeps the bar slim
    // until the user types a longer description.
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Theme(
              data: theme.copyWith(
                inputDecorationTheme: theme.inputDecorationTheme.copyWith(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 10,
                  ),
                ),
              ),
              child: AppTextField(
                controller: controller,
                hint: 'Describe your case...',
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                errorText: errorText,
                onChanged: onChanged,
                onSubmitted: (_) => onSend(),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: IconButton.filled(
              tooltip: 'Send',
              onPressed: loading ? null : onSend,
              icon: const Icon(Icons.send_rounded),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBubble extends StatelessWidget {
  const _ErrorBubble({required this.message, required this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded, size: 20, color: scheme.error),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: context.text.bodyMedium?.copyWith(
                  color: scheme.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
        if (onRetry != null) ...[
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Try again',
            variant: AppButtonVariant.outline,
            size: AppButtonSize.small,
            onPressed: onRetry,
          ),
        ],
      ],
    );
  }
}

class _PrivacyStrip extends StatelessWidget {
  const _PrivacyStrip();

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_user_outlined, size: 20, color: scheme.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Your case description stays private and is used only to find '
              'relevant advocates.',
              style: context.text.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClarificationBubble extends StatelessWidget {
  const _ClarificationBubble({
    required this.question,
    required this.active,
    required this.controller,
    required this.errorText,
    required this.onChanged,
    required this.onSubmit,
  });

  final String question;
  final bool active;
  final TextEditingController controller;
  final String? errorText;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.9,
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: semantic.accentContainer,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: semantic.accent.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'One more detail',
                style: context.text.titleMedium?.copyWith(
                  color: semantic.onAccentContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                question,
                style: context.text.bodyMedium?.copyWith(
                  color: context.colors.onSurface,
                ),
              ),
              if (active) ...[
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: controller,
                  hint: 'Your answer',
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  errorText: errorText,
                  onChanged: (_) => onChanged(),
                  onSubmitted: (_) => onSubmit(),
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'Continue matching',
                  icon: Icons.arrow_forward_rounded,
                  expand: true,
                  onPressed: onSubmit,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultsSection extends StatelessWidget {
  const _ResultsSection({required this.result});

  final LawyerMatchSuccess result;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final semantic = context.semantic;
    final lawyers = result.lawyers;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: semantic.infoContainer,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: semantic.onInfoContainer,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Matched area: ${result.detectedDomain}',
                  style: context.text.titleSmall?.copyWith(
                    color: semantic.onInfoContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          lawyers.isEmpty
              ? (result.classificationReason.isNotEmpty
                  ? result.classificationReason
                  : 'No matching advocates were found. Try describing your '
                      'legal issue in more detail.')
              : '${lawyers.length} matching '
                  '${lawyers.length == 1 ? 'advocate' : 'advocates'} found',
          style: context.text.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        for (final lawyer in lawyers) ...[
          const SizedBox(height: AppSpacing.md),
          _LawyerResultCard(lawyer: lawyer),
        ],
      ],
    );
  }
}

class _LawyerResultCard extends StatelessWidget {
  const _LawyerResultCard({required this.lawyer});

  final RecommendedLawyer lawyer;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final semantic = context.semantic;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: lawyer.id.isEmpty
          ? null
          : () => context.push(AppRoutes.lawyerProfile(lawyer.id)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: scheme.primaryContainer,
            child: Text(
              lawyer.initials,
              style: context.text.titleSmall?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        lawyer.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Tooltip(
                      message: 'Verified advocate',
                      child: Icon(
                        Icons.verified_rounded,
                        size: 16,
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  lawyer.primaryPractice,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Icon(Icons.star_rounded, size: 15, color: semantic.accent),
                    const SizedBox(width: 2),
                    Text(
                      lawyer.rating > 0
                          ? lawyer.rating.toStringAsFixed(1)
                          : 'New',
                      style: context.text.labelSmall,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Icon(
                      Icons.location_on_outlined,
                      size: 14,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Text(
                        lawyer.city.isEmpty ? 'Location not listed' : lawyer.city,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Flexible(
                      child: AppStatusBadge(
                        label: lawyer.experienceLabel,
                        kind: AppStatusKind.info,
                      ),
                    ),
                    const Spacer(),
                    if (lawyer.consultationFee > 0)
                      Text(
                        '₹${lawyer.consultationFee}',
                        style: context.text.labelMedium,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Icon(
              Icons.chevron_right_rounded,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviousChatsSheet extends ConsumerWidget {
  const _PreviousChatsSheet({required this.onOpenHistory});

  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.colors;
    final historyAsync = ref.watch(searchHistoryProvider);

    return Container(
      height: MediaQuery.sizeOf(context).height * 0.72,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Previous chats', style: context.text.titleLarge),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: historyAsync.when(
                loading: () => const AppLoader(message: 'Loading chats…'),
                error: (error, _) => AppErrorState(
                  title: 'Couldn’t load chats',
                  message: error is ApiException
                      ? error.message
                      : 'Unable to load previous chats. Please try again.',
                  onRetry: () => ref.invalidate(searchHistoryProvider),
                ),
                data: (entries) {
                  if (entries.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'No previous chats yet',
                      message: 'Describe a case and your matching chats will '
                          'appear here.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screen,
                    ),
                    itemCount: entries.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      final date = formatShortDate(entry.createdAtMillis);
                      return AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.md,
                        ),
                        onTap: () => Navigator.of(context).pop(entry),
                        child: Row(
                          children: [
                            Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 20,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _chatTitle(entry.query),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.titleSmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      entry.domainLabel,
                                      if (date.isNotEmpty) date,
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: scheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.sm,
                AppSpacing.screen,
                AppSpacing.md,
              ),
              child: AppButton(
                label: 'Open full search history',
                variant: AppButtonVariant.outline,
                size: AppButtonSize.small,
                expand: true,
                onPressed: onOpenHistory,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _chatTitle(String query) {
  final firstLine = query.split('\n').first.trim();
  return firstLine.isEmpty ? 'Case search' : firstLine;
}
