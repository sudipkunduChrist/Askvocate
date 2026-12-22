import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../lawyers/data/search_collections_repository.dart';
import '../../../lawyers/domain/lawyer_models.dart';

/// Loads recent search-history chats on its own. Keeping the provider watch
/// here (instead of on HomeScreen) means the history response rebuilding does
/// not rebuild the whole Home feed.
class HomeRecentChatsSection extends ConsumerWidget {
  const HomeRecentChatsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chats =
        ref.watch(searchHistoryProvider).asData?.value ??
        const <SearchHistoryEntry>[];
    if (chats.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: RecentChatsSection(
        chats: chats,
        onChatTap: (chat) =>
            context.push(AppRoutes.findLawyersFor(historyId: chat.id)),
        onViewAll: () => context.push(AppRoutes.searchHistory),
      ),
    );
  }
}

/// Recent lawyer-matching chats stored in search history. Tapping a row
/// reopens that chat session.
class RecentChatsSection extends StatelessWidget {
  const RecentChatsSection({
    super.key,
    required this.chats,
    required this.onChatTap,
    required this.onViewAll,
  });

  final List<SearchHistoryEntry> chats;
  final ValueChanged<SearchHistoryEntry> onChatTap;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    if (chats.isEmpty) return const SizedBox.shrink();
    final scheme = context.colors;
    final visible = chats.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: AppSectionHeader(
            title: 'Recent chats',
            trailing: TextButton(
              onPressed: onViewAll,
              child: const Text('See all'),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final chat in visible)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.xs,
              AppSpacing.screen,
              AppSpacing.xs,
            ),
            child: AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.md,
              ),
              onTap: () => onChatTap(chat),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 18,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _firstLine(chat.query),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            chat.domainLabel,
                            if (formatShortDate(chat.createdAtMillis)
                                case final date when date.isNotEmpty)
                              date,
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
            ),
          ),
      ],
    );
  }
}

String _firstLine(String query) {
  final line = query.split('\n').first.trim();
  return line.isEmpty ? 'Case search' : line;
}
