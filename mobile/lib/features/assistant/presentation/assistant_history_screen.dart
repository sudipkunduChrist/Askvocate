import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/app_backdrop.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loader.dart';
import '../../auth/application/auth_controller.dart';
import '../data/active_chat_store.dart';
import '../data/saved_ai_chat_repository.dart';
import '../domain/assistant_models.dart';

/// Saved Legal Assistant conversations (`GET /api/ai-chats`).
///
/// Opened from the chat AppBar. Tapping a chat pops its id back to
/// [AssistantScreen], and "New chat" pops an empty string to start fresh.
class AssistantHistoryScreen extends ConsumerWidget {
  const AssistantHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chatsAsync = ref.watch(savedAiChatsProvider);

    void startNewChat() {
      if (context.canPop()) {
        context.pop('');
      } else {
        context.go(AppRoutes.assistant);
      }
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('AI Chat History'),
        actions: [
          IconButton(
            tooltip: 'New chat',
            onPressed: startNewChat,
            icon: const Icon(Icons.add_comment_outlined),
          ),
        ],
      ),
      body: AppBackdrop(
        child: SafeArea(
          top: false,
          child: chatsAsync.when(
            loading: () => const AppLoader(message: 'Loading your chats…'),
            error: (error, _) => AppErrorState(
              title: 'Couldn’t load chat history',
              message: error is ApiException
                  ? error.message
                  : 'Could not load chat history.',
              onRetry: () => ref.invalidate(savedAiChatsProvider),
            ),
            data: (chats) {
              if (chats.isEmpty) {
                return AppEmptyState(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: 'No saved chats yet',
                  message:
                      'Start a conversation with the Legal Assistant '
                      'and it will appear here.',
                  actionLabel: 'New chat',
                  onAction: startNewChat,
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.md,
                  AppSpacing.screen,
                  AppSpacing.xxl,
                ),
                itemCount: chats.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) {
                  final chat = chats[index];
                  return _ChatHistoryCard(
                    chat: chat,
                    onOpen: () => context.pop(chat.id),
                    onDelete: () => _delete(context, ref, chat),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    AssistantChatSummary chat,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(savedAiChatRepositoryProvider).deleteChat(chat.id);
      final session = ref.read(authControllerProvider).session;
      if (session != null) {
        final store = ref.read(activeAssistantChatStoreProvider);
        try {
          if (await store.read(session.userId) == chat.id) {
            await store.write(session.userId, null);
          }
        } catch (_) {
          // Active chat preference is best-effort.
        }
      }
      ref.invalidate(savedAiChatsProvider);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Chat deleted')));
    } on ApiException catch (error) {
      _show(messenger, error.message);
    } catch (_) {
      _show(messenger, 'Couldn’t delete this chat. Please try again.');
    }
  }

  void _show(ScaffoldMessengerState messenger, String message) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ChatHistoryCard extends StatelessWidget {
  const _ChatHistoryCard({
    required this.chat,
    required this.onOpen,
    required this.onDelete,
  });

  final AssistantChatSummary chat;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final date = formatShortDate(chat.updatedAtMillis);
    final countLabel =
        '${chat.messageCount} ${chat.messageCount == 1 ? 'message' : 'messages'}';
    final detail = date.isEmpty ? countLabel : '$countLabel · $date';

    return AppCard(
      onTap: onOpen,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 20,
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  chat.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Delete chat',
            onPressed: onDelete,
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
