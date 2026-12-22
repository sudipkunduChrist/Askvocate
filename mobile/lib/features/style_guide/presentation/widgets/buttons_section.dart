import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import 'guide_section.dart';

class ButtonsSection extends StatelessWidget {
  const ButtonsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return GuideSection(
      title: 'Buttons',
      subtitle: 'One AppButton widget covers every variant and state.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Variants', style: context.text.titleSmall),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              AppButton(label: 'Primary', onPressed: () {}),
              AppButton(
                label: 'Secondary',
                onPressed: () {},
                variant: AppButtonVariant.secondary,
              ),
              AppButton(
                label: 'Outline',
                onPressed: () {},
                variant: AppButtonVariant.outline,
              ),
              AppButton(
                label: 'Text button',
                onPressed: () {},
                variant: AppButtonVariant.text,
              ),
              AppButton(
                label: 'Danger',
                onPressed: () {},
                variant: AppButtonVariant.danger,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Icons, loading & disabled', style: context.text.titleSmall),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              AppButton(
                label: 'Find lawyers',
                icon: Icons.search_rounded,
                onPressed: () {},
              ),
              const AppButton(label: 'Uploading…', isLoading: true),
              const AppButton(label: 'Disabled', onPressed: null),
              const AppButton(
                label: 'Disabled',
                onPressed: null,
                variant: AppButtonVariant.outline,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Small size', style: context.text.titleSmall),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              AppButton(
                label: 'Ask AI',
                size: AppButtonSize.small,
                icon: Icons.auto_awesome_rounded,
                onPressed: () {},
              ),
              AppButton(
                label: 'Details',
                size: AppButtonSize.small,
                variant: AppButtonVariant.outline,
                onPressed: () {},
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Full width', style: context.text.titleSmall),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Continue',
            icon: Icons.arrow_forward_rounded,
            expand: true,
            onPressed: () {},
          ),
        ],
      ),
    );
  }
}
