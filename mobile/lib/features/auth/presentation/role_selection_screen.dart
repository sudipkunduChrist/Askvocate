import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/widgets/app_backdrop.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_logo_mark.dart';
import 'widgets/role_option_card.dart';

/// First screen for a signed-out user: choose client or lawyer.
class RoleSelectionScreen extends ConsumerStatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  ConsumerState<RoleSelectionScreen> createState() =>
      _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends ConsumerState<RoleSelectionScreen> {
  bool _isLawyer = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: AppBackdrop(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Brand header stays pinned at the top.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.xl,
                  AppSpacing.screen,
                  0,
                ),
                child: Row(
                  children: [
                    const AppLogoMark(),
                    const SizedBox(width: AppSpacing.md),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [_BrandWordmark()],
                      ),
                    ),
                    // Temporary testing toggle — lives only on this first screen
                    // until the real Settings theme switch is wired up.
                    IconButton(
                      tooltip: isDark
                          ? 'Switch to light theme'
                          : 'Switch to dark theme',
                      onPressed: () => ref
                          .read(themeModeProvider.notifier)
                          .setMode(isDark ? ThemeMode.light : ThemeMode.dark),
                      icon: Icon(
                        isDark
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                      ),
                    ),
                  ],
                ),
              ),
              // Heading, role cards and Continue centre together below it.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const topPad = AppSpacing.xl;
                    // Extra bottom pad lifts the centred block slightly above
                    // true centre so it doesn't feel low under the header.
                    const bottomPad = AppSpacing.xxl + 96.0;
                    final minHeight =
                        (constraints.maxHeight - topPad - bottomPad).clamp(
                          0.0,
                          double.infinity,
                        );
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screen,
                        topPad,
                        AppSpacing.screen,
                        bottomPad,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: minHeight),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'How will you use Askvocate?',
                              style: context.text.headlineMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Choose the experience that fits you.',
                              style: context.text.bodyMedium?.copyWith(
                                color: context.colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            RoleOptionCard(
                              title: 'I need legal help',
                              description:
                                  'Find verified lawyers, book consultations '
                                  'and track your cases in one place.',
                              icon: Icons.person_search_rounded,
                              selected: !_isLawyer,
                              onTap: () => _select(false),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            RoleOptionCard(
                              title: "I'm a lawyer",
                              description:
                                  'List your practice, manage bookings and '
                                  'connect with clients who need you.',
                              icon: Icons.gavel_rounded,
                              useAccent: true,
                              selected: _isLawyer,
                              onTap: () => _select(true),
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            AppButton(
                              label: 'Continue',
                              icon: Icons.arrow_forward_rounded,
                              expand: true,
                              onPressed: () => context.push(
                                AppRoutes.onboardingFor(isLawyer: _isLawyer),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _select(bool isLawyer) {
    if (_isLawyer == isLawyer) return;
    setState(() => _isLawyer = isLawyer);
  }
}

class _BrandWordmark extends StatelessWidget {
  const _BrandWordmark();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Askvocate', style: context.text.headlineMedium),
        Text(
          'Your Legal Advocate, Anytime',
          style: context.text.bodySmall?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
