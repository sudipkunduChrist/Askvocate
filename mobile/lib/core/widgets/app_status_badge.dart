import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum AppStatusKind { success, warning, error, info, neutral }

/// Small rounded status pill used for document states, profile flags, etc.
class AppStatusBadge extends StatelessWidget {
  const AppStatusBadge({
    super.key,
    required this.label,
    required this.kind,
    this.icon,
  });

  final String label;
  final AppStatusKind kind;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final semantic = context.semantic;

    final (Color background, Color foreground) = switch (kind) {
      AppStatusKind.success => (
          semantic.successContainer,
          semantic.onSuccessContainer,
        ),
      AppStatusKind.warning => (
          semantic.warningContainer,
          semantic.onWarningContainer,
        ),
      AppStatusKind.error => (scheme.errorContainer, scheme.onErrorContainer),
      AppStatusKind.info => (semantic.infoContainer, semantic.onInfoContainer),
      AppStatusKind.neutral => (
          scheme.surfaceContainerHigh,
          scheme.onSurfaceVariant,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: 14, color: foreground)
          else
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: foreground, shape: BoxShape.circle),
            ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}
