import 'package:askvocate/app.dart';
import 'package:askvocate/core/network/token_store.dart';
import 'package:askvocate/features/auth/data/auth_repository_impl.dart';
import 'package:askvocate/features/auth/data/google_sign_in_service.dart';
import 'package:askvocate/features/auth/data/session_store.dart';
import 'package:askvocate/features/auth/domain/auth_repository.dart';
import 'package:askvocate/features/auth/domain/auth_session.dart';
import 'package:askvocate/features/auth/domain/user_role.dart';
import 'package:askvocate/features/lawyers/data/search_collections_repository.dart';
import 'package:askvocate/features/lawyers/domain/lawyer_models.dart';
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

const _client = AuthSession(
  userId: 'c1',
  name: 'Asha Verma',
  email: 'asha@example.com',
  role: UserRole.client,
);

const _lawyer = AuthSession(
  userId: 'l1',
  name: 'Rohan Mehta',
  email: 'rohan@example.com',
  role: UserRole.lawyerExperienced,
);

Future<void> _pumpSignedInApp(
  WidgetTester tester,
  AuthSession session, {
  List<SearchHistoryEntry> history = const [],
}) async {
  final container = ProviderContainer(
    overrides: [
      tokenStoreProvider.overrideWithValue(InMemoryTokenStore('token')),
      sessionStoreProvider.overrideWithValue(InMemorySessionStore(session)),
      authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
      googleSignInServiceProvider.overrideWithValue(_FakeGoogleSignIn()),
      searchHistoryProvider.overrideWith((ref) async => history),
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
  await tester.pump(const Duration(milliseconds: 320));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Client session lands in the shell and can switch tabs',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpSignedInApp(tester, _client);

    expect(find.textContaining('Good to see you, Asha'), findsOneWidget);
    expect(find.text('Explore Legal Services'), findsOneWidget);

    // Client shell: Home | Cases | Ask | Messages | Profile.
    expect(find.text('Cases'), findsOneWidget);
    expect(find.text('Ask'), findsOneWidget);

    await tester.tap(find.text('Cases'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Your ongoing cases and upcoming appointments'),
      findsOneWidget,
    );

    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Your conversations with advocates and clients'),
      findsOneWidget,
    );

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Sign Out'), findsOneWidget);
    expect(find.text('Asha Verma'), findsWidgets);

    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();
    expect(find.text('How will you use Askvocate?'), findsOneWidget);
  });

  testWidgets('Back from a non-home tab returns to Home instead of exiting',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpSignedInApp(tester, _client);

    for (final tab in ['Cases', 'Messages', 'Profile']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Good to see you, Asha'), findsNothing,
          reason: 'should have left Home for $tab');

      // Simulate the Android system back button.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Good to see you, Asha'),
        findsOneWidget,
        reason: 'Back from $tab should land on Home',
      );
    }
  });

  testWidgets('Back from the Legal Assistant pops back to the shell',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpSignedInApp(tester, _client);

    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    // App bar title and the legal guide welcome message.
    expect(find.text('Legal Assistant'), findsOneWidget);
    expect(
      find.textContaining('Tell me what happened in your own words'),
      findsOneWidget,
    );
    expect(find.textContaining('Good to see you, Asha'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.textContaining('Good to see you, Asha'), findsOneWidget);
  });

  testWidgets('Home Find an Advocate opens Find Lawyers and Back returns Home',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpSignedInApp(tester, _client);

    await tester.tap(find.text('Find an Advocate').first);
    await tester.pumpAndSettle();
    expect(find.text('Find Your Lawyer'), findsOneWidget);
    expect(find.text('Describe your legal issue'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.textContaining('Good to see you, Asha'), findsOneWidget);
  });

  testWidgets('Home recent chat reopens its stored session', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final historyEntry = SearchHistoryEntry(
      id: 'h1',
      query: 'Tenant deposit dispute',
      detectedDomain: 'Property & Land',
      classificationReason: 'Matched.',
      needsClarification: false,
      clarificationQuestion: '',
      lawyers: const [
        LawyerSnapshot(
          lawyerId: 'ADV-000001',
          name: 'Adv. Nidhi Bose',
          specialty: 'Property Law',
          location: 'Raipur',
          rating: 4.4,
          yearsExperience: 18,
          consultationFee: 5000,
        ),
      ],
      createdAtMillis: DateTime.utc(2026, 12, 20, 10).millisecondsSinceEpoch,
    );

    await _pumpSignedInApp(tester, _client, history: [historyEntry]);

    expect(find.text('Recent chats'), findsOneWidget);
    expect(find.text('Tenant deposit dispute'), findsOneWidget);

    await tester.tap(find.text('Tenant deposit dispute'));
    await tester.pumpAndSettle();

    expect(find.text('Find Your Lawyer'), findsOneWidget);
    expect(find.textContaining('Matched area: Property & Land'), findsOneWidget);
    expect(find.text('Adv. Nidhi Bose'), findsOneWidget);
  });

  testWidgets('Lawyer session gets the Schedule tab and lawyer workspace',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpSignedInApp(tester, _lawyer);

    expect(find.textContaining('Good to see you, Rohan'), findsOneWidget);
    expect(find.text('Your workspace'), findsOneWidget);
    expect(find.text('Schedule'), findsOneWidget);
    expect(find.text('Cases'), findsNothing);
    expect(find.text('Ask'), findsNothing);

    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Your appointments and client schedule'),
      findsOneWidget,
    );
  });
}
