import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../application/auth_controller.dart';
import '../domain/auth_validators.dart';
import 'widgets/auth_footer_link.dart';
import 'widgets/auth_message_banner.dart';
import 'widgets/auth_shell.dart';
import 'widgets/google_auth_button.dart';
import 'widgets/or_divider.dart';

/// Email / Google sign-in. Forgot Password is intentionally omitted until the
/// backend exposes a reset flow.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key, this.role});

  /// `'client'` or `'lawyer'` when arriving from a sign-up screen — controls
  /// where the "Sign Up" link goes. `null` returns to role selection.
  final String? role;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();

  String? _emailError;
  String? _passwordError;
  String? _formError;
  bool _submitting = false;
  bool _googleSubmitting = false;

  bool get _busy => _submitting || _googleSubmitting;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  String get _signUpRoute => switch (widget.role) {
        'lawyer' => AppRoutes.lawyerSignUp,
        'client' => AppRoutes.signUp,
        _ => AppRoutes.roleSelection,
      };

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();

    final emailError = AuthValidators.email(_emailController.text);
    final passwordError = AuthValidators.loginPassword(_passwordController.text);
    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
      _formError = null;
    });
    if (emailError != null || passwordError != null) return;

    setState(() => _submitting = true);
    try {
      await ref.read(authControllerProvider.notifier).signIn(
            email: _emailController.text,
            password: _passwordController.text,
          );
      if (!mounted) return;
      _showMessage('Signed in successfully!');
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

  Future<void> _signInWithGoogle() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _formError = null;
      _googleSubmitting = true;
    });
    try {
      final session =
          await ref.read(authControllerProvider.notifier).signInWithGoogle();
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
      title: 'Welcome Back',
      subtitle: 'Sign in to continue to Askvocate.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _emailController,
            label: 'Email',
            hint: 'you@example.com',
            prefixIcon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            enabled: !_busy,
            errorText: _emailError,
            onChanged: (_) {
              if (_emailError != null || _formError != null) {
                setState(() {
                  _emailError = null;
                  _formError = null;
                });
              }
            },
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            controller: _passwordController,
            focusNode: _passwordFocus,
            label: 'Password',
            hint: 'Enter your password',
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: true,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            enabled: !_busy,
            errorText: _passwordError,
            onChanged: (_) {
              if (_passwordError != null || _formError != null) {
                setState(() {
                  _passwordError = null;
                  _formError = null;
                });
              }
            },
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: AppSpacing.xl),
          AuthMessageBanner(message: _formError),
          AppButton(
            label: 'Sign In',
            expand: true,
            isLoading: _submitting,
            onPressed: _busy ? null : _submit,
          ),
          const SizedBox(height: AppSpacing.xl),
          const OrDivider(),
          const SizedBox(height: AppSpacing.xl),
          GoogleAuthButton(
            label: 'Sign in with Google',
            isLoading: _googleSubmitting,
            onPressed: _busy ? null : _signInWithGoogle,
          ),
          const SizedBox(height: AppSpacing.lg),
          AuthFooterLink(
            prompt: "Don't have an account?",
            actionLabel: 'Sign Up',
            enabled: !_busy,
            onPressed: () => context.pushReplacement(_signUpRoute),
          ),
        ],
      ),
    );
  }
}
