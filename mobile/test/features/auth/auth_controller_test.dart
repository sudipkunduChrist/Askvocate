import 'dart:async';

import 'package:askvocate/core/network/token_store.dart';
import 'package:askvocate/features/auth/application/auth_controller.dart';
import 'package:askvocate/features/auth/data/auth_repository_impl.dart';
import 'package:askvocate/features/auth/data/session_store.dart';
import 'package:askvocate/features/auth/domain/auth_repository.dart';
import 'package:askvocate/features/auth/domain/auth_session.dart';
import 'package:askvocate/features/auth/domain/user_role.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepository implements AuthRepository {
  SessionValidation validation = SessionValidation.valid;
  Completer<SessionValidation>? pending;
  int signOutCalls = 0;

  @override
  Future<SessionValidation> validateSession() =>
      pending?.future ?? Future.value(validation);

  @override
  Future<void> signOut() async => signOutCalls++;

  @override
  Future<AuthSession> signIn({required String email, required String password}) =>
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

const _session = AuthSession(
  userId: 'u1',
  name: 'Asha',
  email: 'asha@example.com',
  role: UserRole.client,
);

void main() {
  late _FakeAuthRepository repository;
  late InMemoryTokenStore tokenStore;
  late InMemorySessionStore sessionStore;

  ProviderContainer makeContainer({String? token, AuthSession? session}) {
    tokenStore = InMemoryTokenStore(token);
    sessionStore = InMemorySessionStore(session);
    repository = _FakeAuthRepository();
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        tokenStoreProvider.overrideWithValue(tokenStore),
        sessionStoreProvider.overrideWithValue(sessionStore),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<bool> restore(ProviderContainer container) {
    return container
        .read(authControllerProvider.notifier)
        .restoreSession(minDisplay: Duration.zero);
  }

  group('AuthController.restoreSession', () {
    test('without a stored session lands signed out and clears leftovers',
        () async {
      final container = makeContainer();

      final loggedIn = await restore(container);
      await pumpEventQueue();

      expect(loggedIn, isFalse);
      expect(container.read(authControllerProvider).status,
          AuthStatus.unauthenticated);
      expect(repository.signOutCalls, 1);
    });

    test('with a valid stored session lands signed in', () async {
      final container = makeContainer(token: 'tok', session: _session);
      repository.validation = SessionValidation.valid;

      final loggedIn = await restore(container);
      await pumpEventQueue();

      expect(loggedIn, isTrue);
      final state = container.read(authControllerProvider);
      expect(state.isAuthenticated, isTrue);
      expect(state.session, _session);
    });

    test('restore returns without waiting for a slow server', () async {
      final container = makeContainer(token: 'tok', session: _session);
      repository.pending = Completer<SessionValidation>();

      final loggedIn = await restore(container);

      expect(loggedIn, isTrue);
      expect(container.read(authControllerProvider).isAuthenticated, isTrue);
      expect(repository.pending!.isCompleted, isFalse);
    });

    test('session rejected in the background is cleared and signs out',
        () async {
      final container = makeContainer(token: 'tok', session: _session);
      repository.validation = SessionValidation.invalid;

      final loggedIn = await restore(container);
      expect(loggedIn, isTrue);
      expect(container.read(authControllerProvider).isAuthenticated, isTrue);

      await pumpEventQueue();

      expect(container.read(authControllerProvider).status,
          AuthStatus.unauthenticated);
      expect(repository.signOutCalls, 1);
    });

    test('unreachable server keeps the cached session signed in', () async {
      final container = makeContainer(token: 'tok', session: _session);
      repository.validation = SessionValidation.unavailable;

      final loggedIn = await restore(container);
      await pumpEventQueue();

      expect(loggedIn, isTrue);
      expect(container.read(authControllerProvider).isAuthenticated, isTrue);
      expect(repository.signOutCalls, 0);
    });

    test('stored profile with a blank token is treated as signed out',
        () async {
      final container = makeContainer(token: '   ', session: _session);

      final loggedIn = await restore(container);
      await pumpEventQueue();

      expect(loggedIn, isFalse);
      expect(container.read(authControllerProvider).status,
          AuthStatus.unauthenticated);
    });
  });

  test('restore reports genuine progress stages', () async {
    final container = makeContainer(token: 'tok', session: _session);
    final progress = <double>[];

    await container.read(authControllerProvider.notifier).restoreSession(
          minDisplay: Duration.zero,
          onProgress: progress.add,
        );
    await pumpEventQueue();

    expect(progress, isNotEmpty);
    expect(progress.last, 1.0);
    // Progress must never move backwards.
    for (var i = 1; i < progress.length; i++) {
      expect(progress[i], greaterThanOrEqualTo(progress[i - 1]));
    }
  });
}
