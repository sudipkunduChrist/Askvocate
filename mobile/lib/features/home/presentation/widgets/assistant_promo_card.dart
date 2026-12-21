import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';

/// Promo card inviting clients to the AI Legal Assistant.
class AssistantPromoCard extends StatelessWidget {
  const AssistantPromoCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;

    return Material(
      color: semantic.heroSurface,
      borderRadius: BorderRadius.circular(AppRadius.xl),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: semantic.onHeroSurface.withValues(alpha: 0.14),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 24,
                  color: semantic.accent,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Have a legal question?',
                      style: context.text.titleMedium?.copyWith(
                        color: semantic.onHeroSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Get preliminary information and understand which type '
                      'of legal professional may be relevant to your concern.',
                      style: context.text.bodySmall?.copyWith(
                        color: semantic.onHeroSurface.withValues(alpha: 0.85),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Start AI chat',
                          style: context.text.labelMedium?.copyWith(
                            color: semantic.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: semantic.accent,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
