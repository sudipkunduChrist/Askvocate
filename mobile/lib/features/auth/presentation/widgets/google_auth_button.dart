import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';

/// "Continue with Google" action styled like every other outline button.
/// The glyph is monochrome so it inherits the theme instead of using
/// hardcoded brand colours.
class GoogleAuthButton extends StatelessWidget {
  const GoogleAuthButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final glyphStyle = context.text.labelLarge?.copyWith(
      fontWeight: FontWeight.w700,
      height: 1,
    );

    return AppButton(
      label: label,
      onPressed: onPressed,
      variant: AppButtonVariant.outline,
      expand: true,
      isLoading: isLoading,
      leading: ExcludeSemantics(
        child: Text('G', style: glyphStyle),
      ),
    );
  }
}
