import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_backdrop.dart';
import '../application/auth_controller.dart';

/// Branded launch screen: the Askvocate emblem, brand name, tagline and a
/// genuine progress bar driven by the real session-restore stages. Plays while
/// the cached session is restored, then routes to Home or Role Selection as
/// soon as that work completes.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const _entranceDuration = Duration(milliseconds: 180);
  // Short 180 ms entrance; navigation does not wait for it:
  //   logo      0.00 – 0.70   (0–126 ms)
  //   brand     0.10 – 0.85   (18–153 ms)
  //   tagline   0.20 – 1.00   (36–180 ms)
  //   progress  0.00 – 0.30   (0–54 ms, then tracks real progress)
  late final AnimationController _entrance;

  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _brandFade;
  late final Animation<double> _brandTracking;
  late final Animation<double> _taglineFade;
  late final Animation<double> _taglineSlide;
  late final Animation<double> _progressFade;

  /// Real boot progress (0..1) reported by [AuthController.restoreSession].
  final ValueNotifier<double> _progress = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: _entranceDuration,
    );

    final logo = CurvedAnimation(
      parent: _entrance,
      curve: const Interval(0.0, 0.70, curve: Curves.easeOutCubic),
    );
    _logoFade = Tween<double>(begin: 0, end: 1).animate(logo);
    _logoScale = Tween<double>(begin: 0.96, end: 1).animate(logo);

    final brand = CurvedAnimation(
      parent: _entrance,
      curve: const Interval(0.10, 0.85, curve: Curves.easeOut),
    );
    _brandFade = Tween<double>(begin: 0, end: 1).animate(brand);
    _brandTracking = Tween<double>(begin: 4, end: 0).animate(brand);

    final tagline = CurvedAnimation(
      parent: _entrance,
      curve: const Interval(0.20, 1.0, curve: Curves.easeOutCubic),
    );
    _taglineFade = Tween<double>(begin: 0, end: 1).animate(tagline);
    _taglineSlide = Tween<double>(begin: 10, end: 0).animate(tagline);

    final progress = CurvedAnimation(
      parent: _entrance,
      curve: const Interval(0.0, 0.30, curve: Curves.easeOut),
    );
    _progressFade = Tween<double>(begin: 0, end: 1).animate(progress);

    _entrance.forward();
    _decideNextScreen();
  }

  Future<void> _decideNextScreen() async {
    final loggedIn = await ref
        .read(authControllerProvider.notifier)
        .restoreSession(
          onProgress: (value) {
            if (mounted) _progress.value = value;
          },
        );
    if (!mounted) return;
    context.go(loggedIn ? AppRoutes.home : AppRoutes.roleSelection);
  }

  @override
  void dispose() {
    _entrance.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconBrightness = isDark ? Brightness.light : Brightness.dark;
    final brandStyle = context.text.displayMedium;
    final baseTracking = brandStyle?.letterSpacing ?? 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
        statusBarIconBrightness: iconBrightness,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarIconBrightness: iconBrightness,
      ),
      child: Scaffold(
        body: AppBackdrop(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FadeTransition(
                  opacity: _logoFade,
                  child: ScaleTransition(
                    scale: _logoScale,
                    child: Image.asset(
                      'assets/images/app_logo.png',
                      width: 112,
                      height: 112,
                      semanticLabel: 'Askvocate logo',
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                AnimatedBuilder(
                  animation: _entrance,
                  builder: (context, _) => Opacity(
                    opacity: _brandFade.value,
                    child: Text(
                      'Askvocate',
                      style: brandStyle?.copyWith(
                        color: scheme.onSurface,
                        letterSpacing: baseTracking + _brandTracking.value,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AnimatedBuilder(
                  animation: _entrance,
                  builder: (context, child) => Opacity(
                    opacity: _taglineFade.value,
                    child: Transform.translate(
                      offset: Offset(0, _taglineSlide.value),
                      child: child,
                    ),
                  ),
                  child: Text(
                    'Legal help, made accessible',
                    style: context.text.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                FadeTransition(
                  opacity: _progressFade,
                  child: ValueListenableBuilder<double>(
                    valueListenable: _progress,
                    builder: (context, progress, _) => _BootProgressBar(
                      progress: progress,
                      trackColor: scheme.primary.withValues(alpha: 0.18),
                      fillColor: scheme.primary,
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

/// Determinate loading bar that fills according to real boot progress, as in
/// the legacy splash (200dp x 4dp track).
class _BootProgressBar extends StatelessWidget {
  const _BootProgressBar({
    required this.progress,
    required this.trackColor,
    required this.fillColor,
  });

  final double progress;
  final Color trackColor;
  final Color fillColor;

  static const _width = 200.0;
  static const _height = 4.0;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    return Semantics(
      label: 'Loading',
      value: '${(clamped * 100).round()}%',
      child: SizedBox(
        width: _width,
        height: _height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: ColoredBox(
            color: trackColor,
            child: Align(
              alignment: Alignment.centerLeft,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: clamped),
                duration: const Duration(milliseconds: 90),
                curve: Curves.easeOut,
                builder: (context, value, _) => Container(
                  width: _width * value,
                  height: _height,
                  color: fillColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
