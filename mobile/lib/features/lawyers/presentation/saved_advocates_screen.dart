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

/// Saved searches with their matched advocates (`GET /api/saved-searches`).
class SavedAdvocatesScreen extends ConsumerWidget {
  const SavedAdvocatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savedAsync = ref.watch(savedSearchesProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Saved Advocates'),
      ),
      body: AppBackdrop(
        child: SafeArea(
          top: false,
          child: savedAsync.when(
            loading: () => const AppLoader(message: 'Loading saved advocates…'),
            error: (error, _) => AppErrorState(
              title: 'Couldn’t load saved advocates',
              message: error is ApiException
                  ? error.message
                  : 'Unable to load your saved advocates. Please try again.',
              onRetry: () => ref.invalidate(savedSearchesProvider),
            ),
            data: (searches) {
              if (searches.isEmpty) {
                return AppEmptyState(
                  icon: Icons.bookmark_border_rounded,
                  title: 'No saved advocates yet',
                  message: 'Save a search from your history to keep matched '
                      'advocates handy.',
                  actionLabel: 'Find Lawyers',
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
                itemCount: searches.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) {
                  final search = searches[index];
                  return _SavedSearchCard(
                    search: search,
                    onDelete: () => _delete(context, ref, search),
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
    SavedSearch search,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(searchCollectionsRepositoryProvider).deleteSaved(search.id);
      ref.invalidate(savedSearchesProvider);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Removed from saved')));
    } on ApiException catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Couldn’t remove this saved search. Please try again.'),
          ),
        );
    }
  }
}

class _SavedSearchCard extends StatelessWidget {
  const _SavedSearchCard({
    required this.search,
    required this.onDelete,
    required this.onLawyerTap,
  });

  final SavedSearch search;
  final VoidCallback onDelete;
  final ValueChanged<LawyerSnapshot> onLawyerTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final date = formatShortDate(search.createdAtMillis);

    return AppCard(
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
                  label: search.domainLabel,
                  kind: AppStatusKind.info,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton(
                tooltip: 'Remove saved search',
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  search.query.isNotEmpty ? search.query : search.name,
                  style: context.text.bodyMedium,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
                if (date.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Saved $date',
                    style: context.text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (search.lawyers.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const Divider(height: 1),
                  const SizedBox(height: AppSpacing.xs),
                  for (final lawyer in search.lawyers)
                    _SavedLawyerRow(
                      lawyer: lawyer,
                      onTap: () => onLawyerTap(lawyer),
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

class _SavedLawyerRow extends StatelessWidget {
  const _SavedLawyerRow({required this.lawyer, required this.onTap});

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
              radius: 16,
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
                  Text(
                    [
                      lawyer.specialty,
                      lawyer.location,
                    ].where((part) => part.isNotEmpty).join(' • '),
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
