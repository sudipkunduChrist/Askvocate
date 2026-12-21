import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_state.dart';
import '../../../../core/widgets/app_loader.dart';
import 'guide_section.dart';

class StatesSection extends StatelessWidget {
  const StatesSection({super.key});

  @override
  Widget build(BuildContext context) {
    return GuideSection(
      title: 'Loading, empty & error',
      subtitle: 'Shared widgets so every screen handles all three states the '
          'same way.',
      child: Column(
        children: [
          const AppCard(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: AppLoader(message: 'Loading your documents…'),
          ),
          const SizedBox(height: AppSpacing.sm),
          const AppSkeletonList(itemCount: 2),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: AppEmptyState(
              icon: Icons.history_rounded,
              title: 'No searches yet',
              message:
                  'Describe your legal issue to find matching advocates near you.',
              actionLabel: 'Find lawyers',
              onAction: () {},
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: AppErrorState(
              message:
                  'The AI matching service is currently unavailable. Please try again in a moment.',
              onRetry: () {},
            ),
          ),
        ],
      ),
    );
  }
}
