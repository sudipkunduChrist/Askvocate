import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum AppButtonVariant { primary, secondary, outline, text, danger, inverse }

enum AppButtonSize { medium, small }

/// The only button used across the app. Variant colours and sizing come from
/// the theme so screens never hardcode colours or heights.
///
/// Palette:
///  * primary  — brand primary gradient fill, white label, pill
///  * secondary — primary outline, primary label, pill
///  * outline  — neutral outline, dark label, pill (Google / neutral actions)
///  * text     — navy label
///  * danger   — error fill, white label, pill
///  * inverse  — light fill on navy hero surfaces
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.medium,
    this.icon,
    this.leading,
    this.isLoading = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;

  /// Optional custom leading widget (e.g. a brand glyph). Takes precedence
  /// over [icon].
  final Widget? leading;
  final bool isLoading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final semantic = context.semantic;
    final isSmall = size == AppButtonSize.small;
    final hasHandler = onPressed != null;
    final enabled = hasHandler && !isLoading;

    final isFilled =
        variant == AppButtonVariant.primary ||
        variant == AppButtonVariant.danger ||
        variant == AppButtonVariant.inverse;
    final isOutlined =
        variant == AppButtonVariant.secondary ||
        variant == AppButtonVariant.outline;
    final hasCustomForeground =
        isFilled || isOutlined || variant == AppButtonVariant.text;

    final foreground = switch (variant) {
      AppButtonVariant.primary => scheme.onPrimary,
      AppButtonVariant.secondary => scheme.primary,
      AppButtonVariant.outline => scheme.onSurface,
      AppButtonVariant.text => scheme.primary,
      AppButtonVariant.danger => scheme.onError,
      AppButtonVariant.inverse => semantic.heroSurface,
    };

    final background = switch (variant) {
      AppButtonVariant.danger => scheme.error,
      AppButtonVariant.inverse => semantic.onHeroSurface,
      _ => Colors.transparent,
    };

    final side = switch (variant) {
      AppButtonVariant.secondary => BorderSide(
        color: scheme.primary,
        width: 1.5,
      ),
      AppButtonVariant.outline => BorderSide(color: scheme.outline, width: 1.2),
      _ => null,
    };

    final minHeight = isSmall ? 44.0 : AppSizes.buttonHeight;
    final horizontalPadding = isSmall ? AppSpacing.lg : AppSpacing.xl;
    final textStyle = isSmall
        ? context.text.labelMedium
        : context.text.labelLarge;
    final disabledBackground = scheme.onSurface.withValues(alpha: 0.12);
    final disabledForeground = scheme.onSurface.withValues(alpha: 0.38);

    // While loading keep the enabled colours and only block interaction.
    bool showsDisabled(Set<WidgetState> states) =>
        states.contains(WidgetState.disabled) && !isLoading;

    Widget buildContent(Color color) {
      if (isLoading) {
        return SizedBox(
          height: AppSizes.iconSm,
          width: AppSizes.iconSm,
          child: CircularProgressIndicator(strokeWidth: 2.2, color: color),
        );
      }
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: AppSpacing.sm),
          ] else if (icon != null) ...[
            Icon(icon, size: AppSizes.iconSm),
            const SizedBox(width: AppSpacing.sm),
          ],
          Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      );
    }

    Widget button;

    if (variant == AppButtonVariant.primary) {
      // Primary action: vertical gradient pill (solid indigo in light mode,
      // lighter-to-deeper blue in dark mode).
      final contentColor = hasHandler ? foreground : disabledForeground;
      button = Semantics(
        button: true,
        enabled: enabled,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              gradient: enabled || isLoading
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        semantic.actionGradientTop,
                        semantic.actionGradientBottom,
                      ],
                    )
                  : null,
              color: enabled || isLoading ? null : disabledBackground,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: InkWell(
              onTap: enabled ? onPressed : null,
              borderRadius: BorderRadius.circular(AppRadius.full),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight, minWidth: 64),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: Center(
                    widthFactor: 1,
                    child: DefaultTextStyle(
                      style: textStyle!.copyWith(color: contentColor),
                      child: IconTheme(
                        data: IconThemeData(
                          color: contentColor,
                          size: AppSizes.iconSm,
                        ),
                        child: buildContent(contentColor),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    } else {
      final buttonStyle = ButtonStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              variant == AppButtonVariant.text ? AppRadius.sm : AppRadius.full,
            ),
          ),
        ),
        minimumSize: WidgetStatePropertyAll(Size(48, minHeight)),
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: horizontalPadding),
        ),
        textStyle: WidgetStatePropertyAll(textStyle),
        backgroundColor: isFilled
            ? WidgetStateProperty.resolveWith((states) {
                if (showsDisabled(states)) return disabledBackground;
                return background;
              })
            : null,
        foregroundColor: hasCustomForeground
            ? WidgetStateProperty.resolveWith((states) {
                if (showsDisabled(states)) return disabledForeground;
                return foreground;
              })
            : null,
        side: side == null
            ? null
            : WidgetStateProperty.resolveWith((states) {
                if (showsDisabled(states)) {
                  return BorderSide(
                    color: side.color.withValues(alpha: 0.45),
                    width: side.width,
                  );
                }
                return side;
              }),
      );

      final content = buildContent(foreground);

      button = switch (variant) {
        AppButtonVariant.secondary ||
        AppButtonVariant.outline => OutlinedButton(
          onPressed: enabled ? onPressed : null,
          style: buttonStyle,
          child: content,
        ),
        AppButtonVariant.text => TextButton(
          onPressed: enabled ? onPressed : null,
          style: buttonStyle,
          child: content,
        ),
        _ => FilledButton(
          onPressed: enabled ? onPressed : null,
          style: buttonStyle,
          child: content,
        ),
      };
    }

    if (!expand) return button;
    return SizedBox(width: double.infinity, child: button);
  }
}
