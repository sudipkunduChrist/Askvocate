import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/widgets/app_button.dart';
import 'widgets/buttons_section.dart';
import 'widgets/cards_section.dart';
import 'widgets/color_section.dart';
import 'widgets/inputs_section.dart';
import 'widgets/sample_screen_section.dart';
import 'widgets/states_section.dart';
import 'widgets/typography_section.dart';

/// Phase 1 design-system preview. Temporary entry screen until Splash and the
/// auth stack arrive in Phase 2.
class StyleGuideScreen extends ConsumerWidget {
  const StyleGuideScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.lg,
            AppSpacing.screen,
            AppSpacing.xxl,
          ),
          children: [
            _StyleGuideHeader(
              mode: mode,
              onCycleTheme: () => ref.read(themeModeProvider.notifier).cycle(),
            ),
            const SizedBox(height: AppSpacing.xl),
            const ColorSection(),
            const TypographySection(),
            const ButtonsSection(),
            const InputsSection(),
            const CardsSection(),
            const SampleScreenSection(),
            const StatesSection(),
          ],
        ),
      ),
    );
  }
}

class _StyleGuideHeader extends StatelessWidget {
  const _StyleGuideHeader({required this.mode, required this.onCycleTheme});

  final ThemeMode mode;
  final VoidCallback onCycleTheme;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final (IconData icon, String label) = switch (mode) {
      ThemeMode.system => (Icons.brightness_auto_rounded, 'System theme'),
      ThemeMode.light => (Icons.light_mode_rounded, 'Light theme'),
      ThemeMode.dark => (Icons.dark_mode_rounded, 'Dark theme'),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: Icon(
                Icons.balance_rounded,
                color: scheme.onPrimary,
                size: 28,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Askvocate', style: context.text.headlineMedium),
                  Text(
                    'Design system · Phase 1 preview',
                    style: context.text.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: context.semantic.accentContainer,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: Text(
                'Tap to preview light / dark',
                style: context.text.labelSmall
                    ?.copyWith(color: context.semantic.onAccentContainer),
              ),
            ),
            const Spacer(),
            AppButton(
              label: label,
              icon: icon,
              variant: AppButtonVariant.outline,
              size: AppButtonSize.small,
              onPressed: onCycleTheme,
            ),
          ],
        ),
      ],
    );
  }
}
