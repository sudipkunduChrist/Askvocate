import 'package:askvocate/app.dart';
import 'package:askvocate/core/network/token_store.dart';
import 'package:askvocate/features/auth/application/auth_controller.dart';
import 'package:askvocate/features/auth/data/auth_repository_impl.dart';
import 'package:askvocate/features/auth/data/google_sign_in_service.dart';
import 'package:askvocate/features/auth/data/session_store.dart';
import 'package:askvocate/features/auth/domain/auth_repository.dart';
import 'package:askvocate/features/auth/domain/auth_session.dart';
import 'package:askvocate/features/auth/domain/user_role.dart';
import 'package:askvocate/features/boot/presentation/boot_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<SessionValidation> validateSession() async => SessionValidation.valid;

  @override
  Future<void> signOut() async {}

  @override
  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) =>
      throw UnimplementedError();

  @override
  Future<AuthSession> signUpClient({
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  }) =>
      throw UnimplementedError();

  @override
  Future<AuthSession> signUpLawyer({
    required UserRole role,
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  }) =>
      throw UnimplementedError();

  @override
  Future<AuthSession?> signInWithGoogle({UserRole? targetRole}) async => null;
}

class _FakeGoogleSignIn implements GoogleSignInService {
  @override
  Future<String?> getIdToken() async => null;

  @override
  Future<void> signOut() async {}
}

const _session = AuthSession(
  userId: 'c1',
  name: 'Asha Verma',
  email: 'asha@example.com',
  role: UserRole.client,
);

Future<void> _pumpApp(
  WidgetTester tester, {
  String? token,
  AuthSession? session,
}) async {
  final container = ProviderContainer(
    overrides: [
      tokenStoreProvider.overrideWithValue(InMemoryTokenStore(token)),
      sessionStoreProvider.overrideWithValue(InMemorySessionStore(session)),
      authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
      googleSignInServiceProvider.overrideWithValue(_FakeGoogleSignIn()),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const AskvocateApp(),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('App launches directly into the loading screen and lands on '
      'Role Selection when signed out', (tester) async {
    await _pumpApp(tester);

    // Straight into the loading screen — no intermediate logo screen.
    expect(find.byType(BootScreen), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    // The loader carries the blue/gold brand icon.
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName.contains('app_icon_main'),
      ),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 320));
    await tester.pumpAndSettle();

    expect(find.byType(BootScreen), findsNothing);
    expect(find.text('How will you use Askvocate?'), findsOneWidget);
  });

  testWidgets('Loading screen is driven by the real session restore and lands '
      'fast', (tester) async {
    await _pumpApp(tester, token: 'tok', session: _session);

    expect(find.byType(BootScreen), findsOneWidget);

    // 300 ms minimum display overlaps the real restore.
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pumpAndSettle();

    expect(find.byType(BootScreen), findsNothing);
    expect(find.textContaining('Good to see you, Asha'), findsOneWidget);
  });

  test('restoreSession reports monotonically increasing real stages', () async {
    final tokenStore = InMemoryTokenStore('tok');
    final sessionStore = InMemorySessionStore(_session);
    final container = ProviderContainer(
      overrides: [
        tokenStoreProvider.overrideWithValue(tokenStore),
        sessionStoreProvider.overrideWithValue(sessionStore),
        authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
        googleSignInServiceProvider.overrideWithValue(_FakeGoogleSignIn()),
      ],
    );
    addTearDown(container.dispose);

    final progress = <double>[];
    final loggedIn = await container
        .read(authControllerProvider.notifier)
        .restoreSession(minDisplay: Duration.zero, onProgress: progress.add);

    expect(loggedIn, isTrue);
    expect(progress.first, lessThan(0.65));
    expect(progress, contains(0.65));
    expect(progress.last, 1.0);
    for (var i = 1; i < progress.length; i++) {
      expect(progress[i], greaterThanOrEqualTo(progress[i - 1]));
    }
  });
}
