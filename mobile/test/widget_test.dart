import 'package:askvocate/app.dart';
import 'package:askvocate/core/network/token_store.dart';
import 'package:askvocate/core/theme/theme_mode_provider.dart';
import 'package:askvocate/core/widgets/app_button.dart';
import 'package:askvocate/core/widgets/app_text_field.dart';
import 'package:askvocate/features/auth/data/google_sign_in_service.dart';
import 'package:askvocate/features/auth/data/session_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeGoogleSignIn implements GoogleSignInService {
  @override
  Future<String?> getIdToken() async => null;

  @override
  Future<void> signOut() async {}
}

Widget _buildApp() {
  return ProviderScope(
    overrides: [
      tokenStoreProvider.overrideWithValue(InMemoryTokenStore()),
      sessionStoreProvider.overrideWithValue(InMemorySessionStore()),
      googleSignInServiceProvider.overrideWithValue(_FakeGoogleSignIn()),
    ],
    child: const AskvocateApp(),
  );
}

/// Advances past the splash screen (300 ms minimum display) and its route
/// transition.
Future<void> _passSplash(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 320));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

Future<void> _openSignUpFromRoleSelection(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('Continue'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(find.text('Continue'));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Skip'));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Get Started'));
  await tester.pumpAndSettle();
}

void main() {
  test('default theme is the Lavender + Indigo light theme', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(themeModeProvider), ThemeMode.light);
  });

  testWidgets('Signed-out flow: splash → role selection → onboarding → sign up',
      (tester) async {
    await tester.pumpWidget(_buildApp());
    await tester.pump();
    expect(find.text('Legal help, made accessible'), findsOneWidget);

    await _passSplash(tester);
    expect(find.text('How will you use Askvocate?'), findsOneWidget);
    expect(find.text('I need legal help'), findsOneWidget);
    expect(find.text("I'm a lawyer"), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Continue'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Askvocate!'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text("Let's start exploring"), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Sign up with Google'), findsOneWidget);
  });

  testWidgets('Lawyer role opens lawyer onboarding and sign-up',
      (tester) async {
    await tester.pumpWidget(_buildApp());
    await _passSplash(tester);

    await tester.tap(find.text("I'm a lawyer"));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Continue'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Ready to connect with clients and expand your legal practice?'),
        findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Fresher'), findsOneWidget);
    expect(find.text('Experienced'), findsOneWidget);
  });

  testWidgets('Sign-in validates fields before calling the backend',
      (tester) async {
    await tester.pumpWidget(_buildApp());
    await _passSplash(tester);
    await _openSignUpFromRoleSelection(tester);

    await tester.scrollUntilVisible(
      find.widgetWithText(AppButton, 'Sign In'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(AppButton, 'Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);

    final submitButton = find.byWidgetPredicate(
      (widget) =>
          widget is AppButton &&
          widget.label == 'Sign In' &&
          widget.variant == AppButtonVariant.primary,
    );
    await tester.tap(submitButton);
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.enterText(find.byType(AppTextField).at(0), 'not-an-email');
    await tester.enterText(find.byType(AppTextField).at(1), 'secret1');
    await tester.tap(submitButton);
    await tester.pump();
    expect(find.text('Please enter a valid email address'), findsOneWidget);
    expect(find.text('Password is required'), findsNothing);
  });
}
