import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_backdrop.dart';
import 'onboarding_content.dart';
import 'widgets/onboarding_slide_view.dart';

/// Five-page role-specific onboarding carousel. Mirrors the legacy flow:
/// back steps through pages before leaving, Skip jumps to the final page, and
/// "Get Started" opens the matching sign-up screen.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.isLawyer});

  final bool isLawyer;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  late final List<OnboardingSlide> _slides = onboardingSlidesFor(
    isLawyer: widget.isLawyer,
  );
  int _index = 0;

  int get _lastIndex => _slides.length - 1;
  bool get _isLastSlide => _index == _lastIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    _controller.animateToPage(
      page,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _openSignUp() {
    context.push(AppRoutes.signUpFor(isLawyer: widget.isLawyer));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index > 0) {
          _controller.previousPage(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
          );
        }
      },
      child: Scaffold(
        body: AppBackdrop(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    AppSpacing.md,
                    AppSpacing.screen,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      _CircleIconButton(
                        tooltip: 'Back',
                        icon: Icons.arrow_back_rounded,
                        onPressed: _index > 0
                            ? () => _goTo(0)
                            : () => context.pop(),
                      ),
                      const Spacer(),
                      if (!_isLastSlide) ...[
                        TextButton(
                          onPressed: () => _goTo(_lastIndex),
                          child: const Text('Skip'),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        _CircleIconButton(
                          tooltip: 'Next',
                          icon: Icons.arrow_forward_rounded,
                          filled: true,
                          onPressed: () => _goTo(_index + 1),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _slides.length,
                    onPageChanged: (page) => setState(() => _index = page),
                    itemBuilder: (context, index) => OnboardingSlideView(
                      slide: _slides[index],
                      onGetStarted: _openSignUp,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    AppSpacing.lg,
                    AppSpacing.screen,
                    AppSpacing.xl,
                  ),
                  child: Semantics(
                    label: 'Page ${_index + 1} of ${_slides.length}',
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _slides.length; i++)
                          _Dot(active: i == _index),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.filled = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Material(
      color: filled ? scheme.primary : scheme.surface,
      shape: CircleBorder(
        side: filled ? BorderSide.none : BorderSide(color: scheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(
          icon,
          size: AppSizes.iconMd,
          color: filled ? scheme.onPrimary : scheme.primary,
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      width: active ? 24 : 8,
      height: 8,
      decoration: BoxDecoration(
        color: active ? scheme.primary : scheme.outline,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
    );
  }
}
