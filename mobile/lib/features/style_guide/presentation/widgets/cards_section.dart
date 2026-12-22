import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_status_badge.dart';
import 'guide_section.dart';

class CardsSection extends StatelessWidget {
  const CardsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final semantic = context.semantic;

    return GuideSection(
      title: 'Cards & badges',
      subtitle: 'White surface, 1px outline, 16px radius. Status pills use the '
          'semantic palette.',
      child: Column(
        children: [
          AppCard(
            onTap: () {},
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: scheme.primaryContainer,
                  child: Text(
                    'AS',
                    style: context.text.titleMedium
                        ?.copyWith(color: scheme.onPrimaryContainer),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Adv. Anjali Sharma', style: context.text.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        'Corporate Law · 10 yrs',
                        style: context.text.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const AppStatusBadge(
                        label: 'Verified',
                        kind: AppStatusKind.success,
                        icon: Icons.verified_rounded,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 18,
                          color: semantic.accent,
                        ),
                        const SizedBox(width: 2),
                        Text('4.9', style: context.text.titleSmall),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '120 reviews',
                      style: context.text.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            onTap: () {},
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    Icons.badge_outlined,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Aadhaar Card', style: context.text.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        'Verified on 12 Dec 2026',
                        style: context.text.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const AppStatusBadge(label: 'Verified', kind: AppStatusKind.success),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              const AppStatusBadge(label: 'Verified', kind: AppStatusKind.success),
              const AppStatusBadge(
                label: 'Pending review',
                kind: AppStatusKind.warning,
                icon: Icons.schedule_rounded,
              ),
              const AppStatusBadge(
                label: 'Failed',
                kind: AppStatusKind.error,
                icon: Icons.error_outline_rounded,
              ),
              AppStatusBadge(
                label: 'Info',
                kind: AppStatusKind.info,
                icon: Icons.info_outline_rounded,
              ),
              const AppStatusBadge(label: 'Not uploaded', kind: AppStatusKind.neutral),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: semantic.successContainer,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: semantic.onSuccessContainer,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'All required documents verified.',
                    style: context.text.bodyMedium
                        ?.copyWith(color: semantic.onSuccessContainer),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
