import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_backdrop.dart';
import '../../../../core/widgets/app_logo_mark.dart';

/// Shared layout for the sign-in / sign-up screens: the top brand bar stays
/// pinned at the top, while the title, subtitle and form are vertically
/// centred together in the remaining space (and scrollable when taller or
/// when the keyboard is open).
class AuthShell extends StatelessWidget {
  const AuthShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final canGoBack = GoRouter.of(context).canPop();

    return Scaffold(
      body: AppBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.sm,
                  AppSpacing.xs,
                  AppSpacing.screen,
                  AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    if (canGoBack)
                      IconButton(
                        tooltip: 'Back',
                        onPressed: () => context.pop(),
                        icon: const Icon(Icons.arrow_back_rounded),
                      )
                    else
                      const SizedBox(width: AppSpacing.md),
                    const AppLogoMark(size: 32),
                    const SizedBox(width: AppSpacing.sm),
                    Text('Askvocate', style: context.text.titleMedium),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const topPad = AppSpacing.sm;
                    const bottomPad = AppSpacing.lg;
                    final minHeight =
                        (constraints.maxHeight - topPad - bottomPad).clamp(
                          0.0,
                          double.infinity,
                        );
                    return SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screen,
                        topPad,
                        AppSpacing.screen,
                        bottomPad,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: minHeight),
                        // Bias the block slightly above true centre without
                        // adding layout height, so screens that fit need no
                        // scrolling (small screens / open keyboard still scroll).
                        child: Align(
                          alignment: const Alignment(0, -0.16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(title, style: context.text.headlineMedium),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                subtitle,
                                style: context.text.bodyMedium?.copyWith(
                                  color: context.colors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              child,
                            ],
                          ),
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
}
