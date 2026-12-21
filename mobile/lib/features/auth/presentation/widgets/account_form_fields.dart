import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_text_field.dart';

/// Shared name / email / password / confirm-password fields for the sign-up
/// screens. Errors are supplied by the parent so validation stays in one place.
class AccountFormFields extends StatelessWidget {
  const AccountFormFields({
    super.key,
    required this.nameController,
    required this.emailController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.nameError,
    required this.emailError,
    required this.passwordError,
    required this.confirmPasswordError,
    required this.enabled,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final String? nameError;
  final String? emailError;
  final String? passwordError;
  final String? confirmPasswordError;
  final bool enabled;
  final VoidCallback? onChanged;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    // Compact field padding (12px vertical) keeps all four sign-up fields on
    // one screen with the action buttons and footer, so the page needs no
    // scrolling on standard phones.
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
        ),
      ),
      child: Column(
        children: [
          AppTextField(
            controller: nameController,
            label: 'Full Name',
            hint: 'Your full name',
            prefixIcon: Icons.person_outline_rounded,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            enabled: enabled,
            errorText: nameError,
            onChanged: (_) => onChanged?.call(),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: emailController,
            label: 'Email',
            hint: 'you@example.com',
            prefixIcon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            enabled: enabled,
            errorText: emailError,
            onChanged: (_) => onChanged?.call(),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: passwordController,
            label: 'Password',
            hint: 'At least 6 characters',
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: true,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            enabled: enabled,
            errorText: passwordError,
            onChanged: (_) => onChanged?.call(),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: confirmPasswordController,
            label: 'Confirm Password',
            hint: 'Re-enter your password',
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: true,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            enabled: enabled,
            errorText: confirmPasswordError,
            onChanged: (_) => onChanged?.call(),
            onSubmitted: (_) => onSubmitted?.call(),
          ),
        ],
      ),
    );
  }
}
