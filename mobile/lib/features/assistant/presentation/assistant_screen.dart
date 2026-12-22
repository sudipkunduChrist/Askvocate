import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_backdrop.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../auth/application/auth_controller.dart';
import '../../lawyers/data/lawyer_discovery_repository.dart';
import '../application/assistant_controller.dart';
import '../data/active_chat_store.dart';
import '../data/legal_assistant_repository.dart';
import '../data/saved_ai_chat_repository.dart';
import '../domain/assistant_models.dart';
import 'widgets/assistant_message_widgets.dart';

/// Full-screen Legal Assistant: a multi-turn legal-information chat with
/// inline lawyer matching, saved conversations and history.
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen>
    with WidgetsBindingObserver {
  late final AssistantController _controller;
  final _messageController = TextEditingController();
  final _composerFocusNode = FocusNode();
  final _scrollController = ScrollController();
  final List<GlobalKey> _messageKeys = [];
  List<AssistantMessage> _lastMessages = const [];
  String? _inputError;
  Offset? _keyboardDismissSwipeStart;

  static const _keyboardDismissEdgeWidth = 28.0;
  static const _keyboardDismissSwipeDistance = 30.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _composerFocusNode.addListener(_onComposerFocusChanged);
    final userId =
        ref.read(authControllerProvider).session?.userId.trim() ?? '';
    _controller = AssistantController(
      assistantRepository: ref.read(legalAssistantRepositoryProvider),
      discoveryRepository: ref.read(lawyerDiscoveryRepositoryProvider),
      savedChats: ref.read(savedAiChatRepositoryProvider),
      activeChatStore: ref.read(activeAssistantChatStoreProvider),
      userId: userId,
      onChatsChanged: () {
        if (mounted) ref.invalidate(savedAiChatsProvider);
      },
    );
    _controller.addListener(_onControllerChanged);
    _lastMessages = List.of(_controller.state.messages);
    _messageKeys.add(GlobalKey());
    unawaited(_controller.resumeActiveChat());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _composerFocusNode.removeListener(_onComposerFocusChanged);
    _controller
      ..removeListener(_onControllerChanged)
      ..dispose();
    _messageController.dispose();
    _composerFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool _isEditingText() {
    if (_composerFocusNode.hasFocus) return true;
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null || !primary.hasFocus) return false;
    return primary.context?.findAncestorWidgetOfExactType<EditableText>() !=
        null;
  }

  void _onPointerDown(PointerDownEvent event) {
    _keyboardDismissSwipeStart = null;
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (!keyboardVisible && !_isEditingText()) return;
    if (event.position.dx <= _keyboardDismissEdgeWidth) {
      _keyboardDismissSwipeStart = event.position;
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    final start = _keyboardDismissSwipeStart;
    if (start == null) return;
    final delta = event.position - start;
    if (delta.dx >= _keyboardDismissSwipeDistance &&
        delta.dx > delta.dy.abs() * 1.2) {
      _keyboardDismissSwipeStart = null;
      _dismissKeyboardIfActive();
    }
  }

  void _onPointerEnd(PointerEvent event) {
    _keyboardDismissSwipeStart = null;
  }

  /// Hides the keyboard if a text input (composer or clarification field) is
  /// active. Returns true when the back action was consumed by dismissing it.
  bool _dismissKeyboardIfActive() {
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (!keyboardVisible && !_isEditingText()) return false;
    FocusManager.instance.primaryFocus?.unfocus();
    return true;
  }

  void _onComposerFocusChanged() {
    if (!mounted) return;
    if (_composerFocusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollToBottom();
      });
    }
    // Rebuild so PopScope.canPop reflects the keyboard/focus state.
    setState(() {});
  }

  void _onComposerTap() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToBottom();
    });
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (!mounted) return;
    // Keep the newest messages above the keyboard while it animates open.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isEditingText()) return;
      if (MediaQuery.viewInsetsOf(context).bottom > 0) {
        _scrollToBottom(animate: false);
      }
    });
  }

  void _syncMessageKeys(int count) {
    while (_messageKeys.length < count) {
      _messageKeys.add(GlobalKey());
    }
    if (_messageKeys.length > count) {
      _messageKeys.removeRange(count, _messageKeys.length);
    }
  }

  void _onControllerChanged() {
    final next = _controller.state.messages;
    _syncMessageKeys(next.length);
    final previous = _lastMessages;
    int? changedIndex;
    if (next.length == previous.length) {
      for (var i = 0; i < next.length; i++) {
        if (next[i].id != previous[i].id) continue;
        if (next[i].isMatching != previous[i].isMatching ||
            next[i].matchingResult != previous[i].matchingResult ||
            next[i].matchingError != previous[i].matchingError) {
          changedIndex = i;
          break;
        }
      }
    }
    _lastMessages = List.of(next);
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (changedIndex != null && changedIndex < _messageKeys.length) {
        final target = _messageKeys[changedIndex].currentContext;
        if (target != null) {
          Scrollable.ensureVisible(
            target,
            alignment: 0.05,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
          return;
        }
      }
      _scrollToBottom();
    });
  }

  void _scrollToBottom({bool animate = true}) {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (!position.hasContentDimensions) return;
    if (animate) {
      _scrollController.animateTo(
        position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    } else {
      _scrollController.jumpTo(position.maxScrollExtent);
    }
  }

  void _goBack() {
    if (_dismissKeyboardIfActive()) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  Future<void> _openHistory() async {
    final selected = await context.push<String>(AppRoutes.assistantHistory);
    if (!mounted) return;
    if (selected == null) {
      // The active chat may have been deleted from history; resync.
      unawaited(_controller.resumeActiveChat());
      return;
    }
    if (selected.isEmpty) {
      _startNewChat();
    } else {
      unawaited(_controller.openChat(selected));
    }
  }

  void _startNewChat() {
    if (_controller.state.loading || _controller.state.openingChat) return;
    _controller.newChat();
    _messageController.clear();
    if (_inputError != null) {
      setState(() => _inputError = null);
    }
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _send() {
    final state = _controller.state;
    if (state.loading || state.openingChat || state.error != null) return;
    final text = _messageController.text.trim();
    if (text.length < AssistantController.minMessageLength) {
      setState(() {
        _inputError = 'Please enter at least 3 characters.';
      });
      return;
    }
    if (text.length > AssistantController.maxMessageLength) {
      setState(() {
        _inputError =
            'Please keep your message under '
            '${AssistantController.maxMessageLength} characters.';
      });
      return;
    }
    if (_inputError != null) setState(() => _inputError = null);
    _messageController.clear();
    unawaited(_controller.send(text));
  }

  void _submitClarification(String messageId, String answer) {
    unawaited(_controller.findLawyers(messageId, clarificationAnswer: answer));
  }

  void _openLawyer(AssistantLawyer lawyer) {
    if (lawyer.id.trim().isEmpty) return;
    context.push(AppRoutes.assistantLawyerProfile(lawyer.id));
  }

  @override
  Widget build(BuildContext context) {
    final state = _controller.state;
    _syncMessageKeys(state.messages.length);
    final editing = _isEditingText();
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    // While editing, PopScope disables the native iOS swipe-back gesture so
    // the route cannot pop under the keyboard. This Listener recognizes a
    // left-edge swipe in that state and dismisses the keyboard instead.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerEnd,
      onPointerCancel: _onPointerEnd,
      child: PopScope(
        canPop: !editing && !keyboardVisible,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          _dismissKeyboardIfActive();
        },
        child: Scaffold(
          appBar: AppBar(
            toolbarHeight: 64,
            leading: IconButton(
              tooltip: 'Back',
              onPressed: _goBack,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            title: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Legal Assistant'),
                const SizedBox(height: 1),
                Text(
                  'Preliminary legal information',
                  style: context.text.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Chat history',
                onPressed: _openHistory,
                icon: const Icon(Icons.history_rounded),
              ),
              IconButton(
                tooltip: 'New chat',
                onPressed: _startNewChat,
                icon: const Icon(Icons.add_comment_outlined),
              ),
            ],
          ),
          body: AppBackdrop(
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  const _NoticeBanner(),
                  Expanded(
                    child: state.openingChat
                        ? const AppLoader(message: 'Opening chat…')
                        : _buildChat(context, state),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChat(BuildContext context, AssistantState state) {
    final messages = state.messages;
    final itemCount = messages.length + (state.loading ? 1 : 0);
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.md,
              AppSpacing.screen,
              AppSpacing.lg,
            ),
            itemCount: itemCount,
            itemBuilder: (context, index) {
              if (index >= messages.length) {
                return const Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.md),
                  child: AssistantTypingBubble(),
                );
              }
              final message = messages[index];
              return Padding(
                key: _messageKeys.length > index ? _messageKeys[index] : null,
                padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                child: AssistantMessageView(
                  message: message,
                  onFindLawyers: (id) => unawaited(_controller.findLawyers(id)),
                  onClarification: _submitClarification,
                  onLawyerTap: _openLawyer,
                ),
              );
            },
          ),
        ),
        if (state.error != null)
          _RetryBar(
            message: state.error!,
            onRetry: () => unawaited(_controller.retry()),
          ),
        _Composer(
          controller: _messageController,
          focusNode: _composerFocusNode,
          loading: state.loading,
          blockedByError: state.error != null,
          errorText: _inputError,
          onTap: _onComposerTap,
          onChanged: (_) {
            if (_inputError != null) setState(() => _inputError = null);
          },
          onSend: _send,
        ),
      ],
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner();

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return Container(
      width: double.infinity,
      color: semantic.warningContainer,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              Icons.info_outline_rounded,
              size: 16,
              color: semantic.onWarningContainer,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'General legal information only—not a substitute for advice '
              'from a qualified advocate. If anyone is in immediate danger, '
              'contact local emergency services.',
              style: context.text.bodySmall?.copyWith(
                color: semantic.onWarningContainer,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RetryBar extends StatelessWidget {
  const _RetryBar({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: context.text.bodySmall?.copyWith(
                color: scheme.onErrorContainer,
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry response')),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.loading,
    required this.blockedByError,
    required this.errorText,
    required this.onTap,
    required this.onChanged,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool loading;
  final bool blockedByError;
  final String? errorText;
  final VoidCallback onTap;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final theme = Theme.of(context);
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
                focusNode: focusNode,
                hint: 'Describe what happened…',
                maxLines: 4,
                maxLength: AssistantController.maxMessageLength,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                errorText: errorText,
                onTap: onTap,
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
              onPressed: loading || blockedByError ? null : onSend,
              icon: const Icon(Icons.send_rounded),
            ),
          ),
        ],
      ),
    );
  }
}
