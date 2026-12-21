import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_button.dart';
import '../application/auth_controller.dart';
import '../domain/auth_validators.dart';
import '../domain/user_role.dart';
import 'widgets/account_form_fields.dart';
import 'widgets/auth_footer_link.dart';
import 'widgets/auth_message_banner.dart';
import 'widgets/auth_shell.dart';
import 'widgets/google_auth_button.dart';
import 'widgets/or_divider.dart';
import 'widgets/role_segmented_control.dart';

/// Lawyer registration with a Fresher / Experienced toggle that selects the
/// backend endpoint (POST /api/users/register/lawyer/fresher|experienced).
class LawyerSignUpScreen extends ConsumerStatefulWidget {
  const LawyerSignUpScreen({super.key});

  @override
  ConsumerState<LawyerSignUpScreen> createState() => _LawyerSignUpScreenState();
}

class _LawyerSignUpScreenState extends ConsumerState<LawyerSignUpScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _experienced = false;
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;
  String? _formError;
  bool _submitting = false;
  bool _googleSubmitting = false;

  bool get _busy => _submitting || _googleSubmitting;
  UserRole get _role =>
      _experienced ? UserRole.lawyerExperienced : UserRole.lawyerFresher;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _clearErrors() {
    if (_nameError == null &&
        _emailError == null &&
        _passwordError == null &&
        _confirmError == null &&
        _formError == null) {
      return;
    }
    setState(() {
      _nameError = null;
      _emailError = null;
      _passwordError = null;
      _confirmError = null;
      _formError = null;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();

    final nameError = AuthValidators.name(_nameController.text);
    final emailError = AuthValidators.email(_emailController.text);
    final passwordError = AuthValidators.newPassword(_passwordController.text);
    final confirmError = AuthValidators.confirmPassword(
      _confirmController.text,
      _passwordController.text,
    );
    setState(() {
      _nameError = nameError;
      _emailError = emailError;
      _passwordError = passwordError;
      _confirmError = confirmError;
      _formError = null;
    });
    if (nameError != null ||
        emailError != null ||
        passwordError != null ||
        confirmError != null) {
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref.read(authControllerProvider.notifier).signUpLawyer(
            role: _role,
            name: _nameController.text,
            email: _emailController.text,
            password: _passwordController.text,
            confirmPassword: _confirmController.text,
          );
      if (!mounted) return;
      _showMessage('Account created! Welcome.');
      context.go(AppRoutes.home);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _formError = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _formError = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _signUpWithGoogle() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _formError = null;
      _googleSubmitting = true;
    });
    try {
      final session = await ref
          .read(authControllerProvider.notifier)
          .signInWithGoogle(targetRole: _role);
      if (!mounted) return;
      if (session == null) return; // User closed the account picker.
      _showMessage('Signed in with Google');
      context.go(AppRoutes.home);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _formError = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _formError = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _googleSubmitting = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      title: 'Create Account',
      subtitle: 'Register as a legal professional to connect with clients.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RoleSegmentedControl(
            experienced: _experienced,
            enabled: !_busy,
            onChanged: (value) {
              if (_experienced == value) return;
              setState(() {
                _experienced = value;
                _formError = null;
              });
            },
          ),
          const SizedBox(height: AppSpacing.xl),
          AccountFormFields(
            nameController: _nameController,
            emailController: _emailController,
            passwordController: _passwordController,
            confirmPasswordController: _confirmController,
            nameError: _nameError,
            emailError: _emailError,
            passwordError: _passwordError,
            confirmPasswordError: _confirmError,
            enabled: !_busy,
            onChanged: _clearErrors,
            onSubmitted: _submit,
          ),
          const SizedBox(height: AppSpacing.xl),
          AuthMessageBanner(message: _formError),
          AppButton(
            label: 'Sign Up',
            expand: true,
            isLoading: _submitting,
            onPressed: _busy ? null : _submit,
          ),
          const SizedBox(height: AppSpacing.xl),
          const OrDivider(),
          const SizedBox(height: AppSpacing.xl),
          GoogleAuthButton(
            label: 'Sign up with Google',
            isLoading: _googleSubmitting,
            onPressed: _busy ? null : _signUpWithGoogle,
          ),
          const SizedBox(height: AppSpacing.lg),
          AuthFooterLink(
            prompt: 'Already have an account?',
            actionLabel: 'Sign In',
            enabled: !_busy,
            onPressed: () => context.pushReplacement(
              AppRoutes.signInFor(isLawyer: true),
            ),
          ),
        ],
      ),
    );
  }
}
