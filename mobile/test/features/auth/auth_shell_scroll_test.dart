import 'package:askvocate/core/theme/app_theme.dart';
import 'package:askvocate/features/auth/presentation/lawyer_sign_up_screen.dart';
import 'package:askvocate/features/auth/presentation/sign_in_screen.dart';
import 'package:askvocate/features/auth/presentation/sign_up_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget screen) {
  final router = GoRouter(
    routes: [GoRoute(path: '/', builder: (_, _) => screen)],
  );
  addTearDown(router.dispose);
  return ProviderScope(
    child: MaterialApp.router(
      theme: AppTheme.light,
      routerConfig: router,
    ),
  );
}

void _usePhoneViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  // Typical status bar + gesture nav bar.
  tester.view.padding = const FakeViewPadding(top: 32, bottom: 24);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPadding);
}

double _maxScrollExtent(WidgetTester tester) {
  // The outer page scroll (SingleChildScrollView) comes before the text
  // fields' internal scrollables in the tree.
  final scrollable = find.byType(Scrollable).first;
  return tester.state<ScrollableState>(scrollable).position.maxScrollExtent;
}

void main() {
  const phones = <String, Size>{
    '393x852': Size(393, 852),
    '360x800': Size(360, 800),
  };

  for (final entry in phones.entries) {
    final label = entry.key;
    final size = entry.value;

    testWidgets('Client Create Account fits without scrolling on $label',
        (tester) async {
      _usePhoneViewport(tester, size);
      await tester.pumpWidget(_app(const SignUpScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Sign up with Google'), findsOneWidget);
      expect(find.text('Already have an account?'), findsOneWidget);
      expect(_maxScrollExtent(tester), 0,
          reason: 'all elements already fit on $label');
    });

    testWidgets('Lawyer Create Account fits without scrolling on $label',
        (tester) async {
      _usePhoneViewport(tester, size);
      await tester.pumpWidget(_app(const LawyerSignUpScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Fresher'), findsOneWidget);
      expect(find.text('Sign up with Google'), findsOneWidget);
      expect(find.text('Already have an account?'), findsOneWidget);
      expect(_maxScrollExtent(tester), 0,
          reason: 'all elements already fit on $label');
    });
  }

  testWidgets('Sign in still fits without scrolling on 393x852',
      (tester) async {
    _usePhoneViewport(tester, const Size(393, 852));
    await tester.pumpWidget(_app(const SignInScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(_maxScrollExtent(tester), 0);
  });

  testWidgets('Short screens / open keyboard still scroll to reach the footer',
      (tester) async {
    _usePhoneViewport(tester, const Size(393, 600));
    await tester.pumpWidget(_app(const SignUpScreen()));
    await tester.pumpAndSettle();

    expect(_maxScrollExtent(tester), greaterThan(0));
    await tester.scrollUntilVisible(
      find.text('Already have an account?'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Already have an account?'), findsOneWidget);
  });
}
