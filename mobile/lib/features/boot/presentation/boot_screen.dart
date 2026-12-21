import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_backdrop.dart';
import '../../auth/application/auth_controller.dart';

/// Launch loading screen shown directly on app start.
///
/// Restores the saved session for real and reports genuine progress (secure
/// storage read → session restore), then routes to Home or Role Selection as
/// soon as the work finishes. The loading ring and status text are driven by
/// the real [AuthController.restoreSession] progress, never a fake timer.
class BootScreen extends ConsumerStatefulWidget {
  const BootScreen({super.key});

  /// Minimum time the loader stays visible so the loading animation is
  /// actually seen; real work usually completes well within this, so boot
  /// stays fast.
  static const minimumVisible = Duration(milliseconds: 300);

  @override
  ConsumerState<BootScreen> createState() => _BootScreenState();
}

class _BootScreenState extends ConsumerState<BootScreen>
    with SingleTickerProviderStateMixin {
  /// Real boot progress (0..1) reported by [AuthController.restoreSession].
  final ValueNotifier<double> _progress = ValueNotifier<double>(0);

  /// Gentle pulse so the loader stays alive while work is in flight.
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _boot();
  }

  Future<void> _boot() async {
    final restore = ref
        .read(authControllerProvider.notifier)
        .restoreSession(
          onProgress: (value) {
            if (mounted) _progress.value = value;
          },
        );
    final minimumVisible = Future<void>.delayed(BootScreen.minimumVisible);

    final loggedIn = await restore;
    await minimumVisible;
    if (!mounted) return;
    context.go(loggedIn ? AppRoutes.home : AppRoutes.roleSelection);
  }

  @override
  void dispose() {
    _pulse.dispose();
    _progress.dispose();
    super.dispose();
  }

  static String _labelFor(double progress) {
    if (progress <= 0.1) return 'Starting up…';
    if (progress < 0.65) return 'Reading your saved session…';
    if (progress < 1.0) return 'Restoring your profile…';
    return 'Almost ready…';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final pulseScale = Tween<double>(begin: 0.97, end: 1.03).animate(
      CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
    );

    return Scaffold(
      body: AppBackdrop(
        child: SafeArea(
          child: Center(
            child: ValueListenableBuilder<double>(
              valueListenable: _progress,
              builder: (context, progress, _) {
                final clamped = progress.clamp(0.0, 1.0);
                return Semantics(
                  label: 'Loading your workspace',
                  value: '${(clamped * 100).round()}%',
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 116,
                        height: 116,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 116,
                              height: 116,
                              child: TweenAnimationBuilder<double>(
                                tween: Tween<double>(end: clamped),
                                duration: const Duration(milliseconds: 120),
                                curve: Curves.easeOut,
                                builder: (context, value, _) =>
                                    CircularProgressIndicator(
                                  value: value,
                                  strokeWidth: 4,
                                  strokeCap: StrokeCap.round,
                                  color: scheme.primary,
                                  backgroundColor:
                                      scheme.primary.withValues(alpha: 0.16),
                                ),
                              ),
                            ),
                            ScaleTransition(
                              scale: pulseScale,
                              child: Image.asset(
                                'assets/images/app_icon_main.png',
                                width: 72,
                                height: 72,
                                semanticLabel: 'Askvocate logo',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text('Askvocate', style: context.text.titleLarge),
                      const SizedBox(height: AppSpacing.xs),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: Text(
                          _labelFor(clamped),
                          key: ValueKey<String>(_labelFor(clamped)),
                          style: context.text.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
