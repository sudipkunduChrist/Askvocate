import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository_impl.dart';
import '../data/session_store.dart';
import '../../../core/network/token_store.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_session.dart';
import '../domain/user_role.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

/// App-wide sign-in state. `unknown` only until the splash finishes restoring.
class AuthState {
  const AuthState._(this.status, this.session);

  const AuthState.unknown() : this._(AuthStatus.unknown, null);
  const AuthState.unauthenticated() : this._(AuthStatus.unauthenticated, null);
  const AuthState.authenticated(AuthSession session)
      : this._(AuthStatus.authenticated, session);

  final AuthStatus status;
  final AuthSession? session;

  bool get isAuthenticated => status == AuthStatus.authenticated && session != null;
}

class AuthController extends Notifier<AuthState> {
  /// No artificial hold: route as soon as the cached session is read.
  static const minSplashDisplay = Duration.zero;

  /// Cached reads started before the first frame so secure-storage latency
  /// overlaps with engine start-up.
  Future<(String?, AuthSession?)>? _preload;

  @override
  AuthState build() => const AuthState.unknown();

  /// Begins reading the token and profile from secure storage. Safe to call
  /// multiple times; [restoreSession] reuses the in-flight read.
  void preload() {
    _preload ??= _readStored();
  }

  Future<(String?, AuthSession?)> _readStored() async {
    // Read token and profile concurrently — secure storage is the slow part.
    final results = await Future.wait<Object?>([
      _safeRead(_tokens.read),
      _safeRead(_sessions.read),
    ]);
    return (results[0] as String?, results[1] as AuthSession?);
  }

  AuthRepository get _repo => ref.read(authRepositoryProvider);
  TokenStore get _tokens => ref.read(tokenStoreProvider);
  SessionStore get _sessions => ref.read(sessionStoreProvider);

  /// Restores the cached session on app launch as fast as local storage allows.
  ///
  /// The token and session are read in parallel from secure storage. A cached
  /// session signs the user in immediately; the server is then consulted in
  /// the background and a rejected session (401/403/404/410) is cleared,
  /// which sends the user back to Role Selection. Network trouble keeps the
  /// cached session. With no cached session the user is signed out.
  ///
  /// [onProgress] reports genuine boot stages (0..1) for the splash bar.
  /// Returns `true` when the user should land on Home.
  Future<bool> restoreSession({
    void Function(double progress)? onProgress,
    Duration minDisplay = minSplashDisplay,
  }) async {
    final stopwatch = Stopwatch()..start();
    onProgress?.call(0.1);

    preload();
    final (token, stored) = await _preload!;
    onProgress?.call(0.65);

    if (stored == null || token == null || token.trim().isEmpty) {
      onProgress?.call(0.9);
      // Clear leftovers without blocking launch.
      unawaited(_clearLocal());
      state = const AuthState.unauthenticated();
      onProgress?.call(1.0);
      await _waitRemaining(stopwatch, minDisplay);
      return false;
    }

    onProgress?.call(0.9);
    // Optimistic: trust the locally stored session and route right away.
    state = AuthState.authenticated(stored);
    unawaited(_validateStoredSession(stored));
    onProgress?.call(1.0);
    await _waitRemaining(stopwatch, minDisplay);
    return true;
  }

  /// Background server check for a cached session. Only a definitive server
  /// rejection signs the user out; unreachable/slow servers keep the session.
  Future<void> _validateStoredSession(AuthSession stored) async {
    SessionValidation result;
    try {
      result = await _repo.validateSession();
    } catch (_) {
      return;
    }
    if (result != SessionValidation.invalid) return;

    // Ignore the result if the user signed out or switched accounts meanwhile.
    final current = state;
    if (!current.isAuthenticated || current.session?.userId != stored.userId) {
      return;
    }
    try {
      await _repo.signOut();
    } catch (_) {
      // Best-effort local cleanup; the state change below still signs out.
    }
    if (state.isAuthenticated && state.session?.userId == stored.userId) {
      state = const AuthState.unauthenticated();
    }
  }

  static Future<T?> _safeRead<T>(Future<T?> Function() read) async {
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }

  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async {
    final session = await _repo.signIn(email: email, password: password);
    state = AuthState.authenticated(session);
    return session;
  }

  Future<AuthSession> signUpClient({
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final session = await _repo.signUpClient(
      name: name,
      email: email,
      password: password,
      confirmPassword: confirmPassword,
    );
    state = AuthState.authenticated(session);
    return session;
  }

  Future<AuthSession> signUpLawyer({
    required UserRole role,
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final session = await _repo.signUpLawyer(
      role: role,
      name: name,
      email: email,
      password: password,
      confirmPassword: confirmPassword,
    );
    state = AuthState.authenticated(session);
    return session;
  }

  /// Returns `null` when the user cancels the Google account picker.
  Future<AuthSession?> signInWithGoogle({UserRole? targetRole}) async {
    final session = await _repo.signInWithGoogle(targetRole: targetRole);
    if (session != null) {
      state = AuthState.authenticated(session);
    }
    return session;
  }

  Future<void> signOut() async {
    // Optimistic like boot: drop the in-memory session on the very next frame
    // so the router returns to Role Selection instantly. Secure-storage
    // deletes and the Google sign-out call finish in the background.
    state = const AuthState.unauthenticated();
    try {
      await _repo.signOut();
    } catch (_) {
      // Best-effort cleanup; the in-memory session is already gone.
    }
  }

  Future<void> _clearLocal() async {
    try {
      await _repo.signOut();
    } catch (_) {
      // Clearing local state is best-effort; the user still lands signed out.
    }
  }

  static Future<void> _waitRemaining(Stopwatch watch, Duration minimum) async {
    final left = minimum - watch.elapsed;
    if (left > Duration.zero) {
      await Future<void>.delayed(left);
    }
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);
