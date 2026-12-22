import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../domain/home_models.dart';

/// "Top Rated Lawyers" carousel on the client Home feed.
class TopLawyersSection extends StatelessWidget {
  const TopLawyersSection({
    super.key,
    required this.lawyers,
    required this.onViewAll,
    required this.onLawyerTap,
  });

  final List<FeaturedLawyer> lawyers;
  final VoidCallback onViewAll;
  final ValueChanged<FeaturedLawyer> onLawyerTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: AppSectionHeader(
            title: 'Top Rated Lawyers',
            trailing: TextButton(
              onPressed: onViewAll,
              child: const Text('See all'),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (lawyers.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            child: AppCard(
              child: Text(
                'No advocates listed in this category yet.',
                style: context.text.bodyMedium?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ),
          )
        else
          SizedBox(
            height: 120,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
              itemCount: lawyers.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
              itemBuilder: (context, index) {
                final lawyer = lawyers[index];
                return _TopLawyerCard(
                  lawyer: lawyer,
                  onTap: () => onLawyerTap(lawyer),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _TopLawyerCard extends StatelessWidget {
  const _TopLawyerCard({required this.lawyer, required this.onTap});

  final FeaturedLawyer lawyer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final semantic = context.semantic;

    return SizedBox(
      width: 236,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: scheme.primaryContainer,
                  child: Text(
                    lawyer.initials,
                    style: context.text.labelMedium?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              lawyer.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleSmall,
                            ),
                          ),
                          if (lawyer.isVerified)
                            Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: Tooltip(
                                message: 'Verified advocate',
                                child: Icon(
                                  Icons.verified_rounded,
                                  size: 15,
                                  color: scheme.primary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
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
              ],
            ),
            const Spacer(),
            Row(
              children: [
                Icon(Icons.star_rounded, size: 16, color: semantic.accent),
                const SizedBox(width: 2),
                Text(
                  lawyer.rating.toStringAsFixed(1),
                  style: context.text.labelMedium,
                ),
                const SizedBox(width: 4),
                Text(
                  '(${lawyer.reviewCount})',
                  style: context.text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                Flexible(
                  child: Text(
                    lawyer.location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
