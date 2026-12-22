import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';

/// Selectable role card used on the role selection screen.
///
/// Selected state uses the primary container surface with a primary border,
/// primary icon tile and primary check. Unselected cards use the normal card
/// surface with an amber accent icon for lawyer / info tint for client.
class RoleOptionCard extends StatelessWidget {
  const RoleOptionCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.useAccent = false,
  });

  final String title;
  final String description;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  /// Amber highlight for the lawyer option; info blue otherwise.
  final bool useAccent;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final semantic = context.semantic;

    final background = selected ? scheme.primaryContainer : scheme.surface;
    final foreground = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    final secondary = scheme.onSurfaceVariant;
    final borderColor = selected ? scheme.primary : scheme.outline;

    final iconBackground = selected
        ? scheme.primary
        : (useAccent ? semantic.accentContainer : semantic.infoContainer);
    final iconColor = selected
        ? scheme.onPrimary
        : (useAccent ? semantic.onAccentContainer : semantic.onInfoContainer);

    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: borderColor,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: iconBackground,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(icon, color: iconColor, size: AppSizes.iconMd),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: context.text.titleMedium?.copyWith(
                          color: foreground,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        description,
                        style: context.text.bodySmall?.copyWith(
                          color: secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  size: AppSizes.iconMd,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
