import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../onboarding_content.dart';

/// Renders one onboarding page. Normal pages show an illustration, title and
/// description; the final page carries the "Get Started" call to action.
class OnboardingSlideView extends StatelessWidget {
  const OnboardingSlideView({
    super.key,
    required this.slide,
    required this.onGetStarted,
  });

  final OnboardingSlide slide;
  final VoidCallback onGetStarted;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 176,
            height: 176,
            decoration: BoxDecoration(
              color: slide.isFinal
                  ? semantic.accentContainer
                  : context.colors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              slide.icon,
              size: 80,
              color: slide.isFinal
                  ? semantic.onAccentContainer
                  : context.colors.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text(
            slide.title,
            textAlign: TextAlign.center,
            style: context.text.headlineLarge,
          ),
          if (slide.description.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Text(
                slide.description,
                textAlign: TextAlign.center,
                style: context.text.bodyLarge?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
          if (slide.isFinal) ...[
            const SizedBox(height: AppSpacing.xxl),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: AppButton(
                label: 'Get Started',
                icon: Icons.arrow_forward_rounded,
                expand: true,
                onPressed: onGetStarted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
