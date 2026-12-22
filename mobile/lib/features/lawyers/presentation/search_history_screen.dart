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
import '../../../core/widgets/app_status_badge.dart';
import '../data/search_collections_repository.dart';
import '../domain/lawyer_models.dart';

/// Synced search history for client accounts (`GET /api/search-history`).
/// Entries can be deleted, saved to Saved Advocates, and opened in profiles.
class SearchHistoryScreen extends ConsumerWidget {
  const SearchHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(searchHistoryProvider);
    final saved = ref.watch(savedSearchesProvider).asData?.value ?? const [];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Search History'),
      ),
      body: AppBackdrop(
        child: SafeArea(
          top: false,
          child: historyAsync.when(
            loading: () => const AppLoader(message: 'Loading your searches…'),
            error: (error, _) => AppErrorState(
              title: 'Couldn’t load search history',
              message: error is ApiException
                  ? error.message
                  : 'Unable to load your searches. Please try again.',
              onRetry: () {
                ref.invalidate(searchHistoryProvider);
                ref.invalidate(savedSearchesProvider);
              },
            ),
            data: (entries) {
              if (entries.isEmpty) {
                return AppEmptyState(
                  icon: Icons.history_rounded,
                  title: 'No search history yet',
                  message: 'Your case searches will appear here so you can '
                      'revisit matched advocates anytime.',
                  actionLabel: 'Start a new chat',
                  onAction: () =>
                      context.pushReplacement(AppRoutes.findLawyers),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.md,
                  AppSpacing.screen,
                  AppSpacing.xxl,
                ),
                itemCount: entries.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  final isSaved = saved.any(
                    (search) =>
                        (search.historyId.isNotEmpty &&
                            search.historyId == entry.id) ||
                        (search.query == entry.query &&
                            search.domainLabel == entry.domainLabel),
                  );
                  return _HistoryCard(
                    entry: entry,
                    isSaved: isSaved,
                    onOpen: () =>
                        context.push(AppRoutes.findLawyersFor(historyId: entry.id)),
                    onDelete: () => _delete(context, ref, entry),
                    onSave: isSaved ? null : () => _save(context, ref, entry),
                    onLawyerTap: (lawyer) {
                      if (lawyer.lawyerId.isEmpty) return;
                      context.push(AppRoutes.lawyerProfile(lawyer.lawyerId));
                    },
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
    SearchHistoryEntry entry,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(searchCollectionsRepositoryProvider).deleteHistory(entry.id);
      ref.invalidate(searchHistoryProvider);
      _show(messenger, 'Search removed from history');
    } on ApiException catch (error) {
      _show(messenger, error.message);
    } catch (_) {
      _show(messenger, 'Couldn’t delete this search. Please try again.');
    }
  }

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    SearchHistoryEntry entry,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(searchCollectionsRepositoryProvider).saveSearch(entry.id);
      ref.invalidate(savedSearchesProvider);
      _show(messenger, 'Saved to Saved Advocates');
    } on ApiException catch (error) {
      _show(messenger, error.message);
    } catch (_) {
      _show(messenger, 'Couldn’t save this search. Please try again.');
    }
  }

  void _show(ScaffoldMessengerState messenger, String message) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.entry,
    required this.isSaved,
    required this.onOpen,
    required this.onDelete,
    required this.onSave,
    required this.onLawyerTap,
  });

  final SearchHistoryEntry entry;
  final bool isSaved;
  final VoidCallback onOpen;
  final VoidCallback onDelete;
  final VoidCallback? onSave;
  final ValueChanged<LawyerSnapshot> onLawyerTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final date = formatShortDate(entry.createdAtMillis);
    final shownLawyers = entry.lawyers.take(4).toList();
    final remaining = entry.lawyers.length - shownLawyers.length;

    return AppCard(
      onTap: onOpen,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: AppStatusBadge(
                  label: entry.domainLabel,
                  kind: AppStatusKind.info,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: isSaved ? 'Saved' : 'Save search',
                    onPressed: onSave,
                    icon: Icon(
                      isSaved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      size: 20,
                      color:
                          isSaved ? scheme.primary : scheme.onSurfaceVariant,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete search',
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.query,
                  style: context.text.bodyMedium,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
                if (date.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    date,
                    style: context.text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (shownLawyers.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const Divider(height: 1),
                  const SizedBox(height: AppSpacing.xs),
                  for (final lawyer in shownLawyers)
                    _SnapshotRow(
                      lawyer: lawyer,
                      onTap: () => onLawyerTap(lawyer),
                    ),
                  if (remaining > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        '+$remaining more ${remaining == 1 ? 'advocate' : 'advocates'}',
                        style: context.text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ] else if (entry.needsClarification &&
                    entry.clarificationQuestion.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    entry.clarificationQuestion,
                    style: context.text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SnapshotRow extends StatelessWidget {
  const _SnapshotRow({required this.lawyer, required this.onTap});

  final LawyerSnapshot lawyer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final semantic = context.semantic;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: scheme.primaryContainer,
              child: Text(
                lawyer.initials,
                style: context.text.labelSmall?.copyWith(
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lawyer.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall,
                  ),
                  if (lawyer.specialty.isNotEmpty)
                    Text(
                      lawyer.specialty,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (lawyer.rating > 0) ...[
              Icon(Icons.star_rounded, size: 14, color: semantic.accent),
              const SizedBox(width: 2),
              Text(
                lawyer.rating.toStringAsFixed(1),
                style: context.text.labelSmall,
              ),
            ],
            const SizedBox(width: AppSpacing.xs),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
