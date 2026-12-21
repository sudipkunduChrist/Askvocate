import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';

/// "Already have an account? Sign In" / "Don't have an account? Sign Up".
class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    super.key,
    required this.prompt,
    required this.actionLabel,
    required this.onPressed,
    this.enabled = true,
  });

  final String prompt;
  final String actionLabel;
  final VoidCallback onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            prompt,
            style: context.text.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
          AppButton(
            label: actionLabel,
            onPressed: enabled ? onPressed : null,
            variant: AppButtonVariant.text,
            size: AppButtonSize.small,
          ),
        ],
      ),
    );
  }
}
