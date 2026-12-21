import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';

/// Inline error message shown above auth form actions. Keeps the message in
/// view (unlike a toast) and announces it to screen readers.
class AuthMessageBanner extends StatelessWidget {
  const AuthMessageBanner({super.key, required this.message});

  /// `null` hides the banner with a short fade/size transition.
  final String? message;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final text = message;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: text == null
          ? const SizedBox.shrink()
          : Semantics(
              liveRegion: true,
              child: Container(
                key: ValueKey(text),
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: scheme.error.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: AppSizes.iconSm,
                      color: scheme.onErrorContainer,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        text,
                        style: context.text.bodySmall?.copyWith(
                          color: scheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
