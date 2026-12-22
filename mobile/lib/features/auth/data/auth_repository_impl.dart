import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/token_store.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_session.dart';
import '../domain/user_role.dart';
import 'google_sign_in_service.dart';
import 'session_store.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required this.api,
    required this.tokenStore,
    required this.sessionStore,
    required this.googleSignIn,
  });

  final ApiClient api;
  final TokenStore tokenStore;
  final SessionStore sessionStore;
  final GoogleSignInService googleSignIn;

  // ── Email / password ────────────────────────────────────────────────

  @override
  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async {
    final data = await api.post(
      ApiEndpoints.login,
      data: {'email': email.trim(), 'password': password},
    );
    return _completeAuth(data, fallbackMessage: 'Invalid email or password');
  }

  @override
  Future<AuthSession> signUpClient({
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final data = await api.post(
      ApiEndpoints.registerClient,
      data: _registrationBody(name, email, password, confirmPassword),
    );
    return _completeAuth(
      data,
      expectedRole: UserRole.client,
      authProvider: 'LOCAL',
      fallbackMessage: 'Registration failed. Please try again.',
    );
  }

  @override
  Future<AuthSession> signUpLawyer({
    required UserRole role,
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final path = switch (role) {
      UserRole.lawyerFresher => ApiEndpoints.registerLawyerFresher,
      UserRole.lawyerExperienced => ApiEndpoints.registerLawyerExperienced,
      UserRole.client => throw ArgumentError.value(
        role,
        'role',
        'Not a lawyer role',
      ),
    };
    final data = await api.post(
      path,
      data: _registrationBody(name, email, password, confirmPassword),
    );
    return _completeAuth(
      data,
      expectedRole: role,
      authProvider: 'LOCAL',
      fallbackMessage: 'Registration failed. Please try again.',
    );
  }

  Map<String, String> _registrationBody(
    String name,
    String email,
    String password,
    String confirmPassword,
  ) {
    return {
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
      'confirmPassword': confirmPassword,
    };
  }

  // ── Google Sign-In ──────────────────────────────────────────────────

  @override
  Future<AuthSession?> signInWithGoogle({UserRole? targetRole}) async {
    final String? idToken;
    try {
      idToken = await googleSignIn.getIdToken();
    } on GoogleSignInFailure catch (error) {
      throw ApiException(message: error.message);
    }
    if (idToken == null) return null;

    final body = <String, dynamic>{'idToken': idToken};
    if (targetRole != null) body['targetRole'] = targetRole.wireValue;

    final data = await api.post(ApiEndpoints.googleAuth, data: body);
    return _completeAuth(
      data,
      authProvider: 'GOOGLE',
      fallbackMessage: 'Google sign-in was rejected. Please try again.',
    );
  }

  // ── Session ─────────────────────────────────────────────────────────

  @override
  Future<SessionValidation> validateSession() async {
    try {
      final token = await tokenStore.read();
      if (token == null || token.trim().isEmpty) {
        return SessionValidation.invalid;
      }
      final data = await api.get(ApiEndpoints.session);
      if (data is Map && data['success'] == false) {
        return SessionValidation.invalid;
      }
      return SessionValidation.valid;
    } on ApiException catch (error) {
      if (error.isUnauthorized ||
          error.statusCode == 401 ||
          error.statusCode == 403 ||
          error.statusCode == 404 ||
          error.statusCode == 410) {
        return SessionValidation.invalid;
      }
      return SessionValidation.unavailable;
    } catch (_) {
      return SessionValidation.unavailable;
    }
  }

  @override
  Future<void> signOut() async {
    final token = (await tokenStore.read())?.trim();
    // Local credentials go first so the UI flips and the device is clean
    // immediately, even if the network revoke below is slow or offline.
    await Future.wait([tokenStore.clear(), sessionStore.clear()]);

    Future<void> revokeSession() async {
      if (token == null || token.isEmpty) return;
      try {
        await api.post(
          ApiEndpoints.logout,
          headers: {'Authorization': 'Bearer $token'},
          receiveTimeout: const Duration(seconds: 4),
        );
      } catch (_) {
        // Best effort: the server token expires on its own if unreachable.
      }
    }

    Future<void> leaveGoogle() async {
      try {
        await googleSignIn.signOut();
      } catch (_) {
        // Local credentials are already gone; ignore platform sign-out errors.
      }
    }

    await Future.wait([revokeSession(), leaveGoogle()]);
  }

  // ── Response parsing ────────────────────────────────────────────────

  /// Backend success bodies are `{success: true, user, appToken, ...}`.
  /// Validation and credential failures come back as HTTP 200 with
  /// `{success: false, error: "..."}`, so `success` must always be checked.
  Future<AuthSession> _completeAuth(
    dynamic data, {
    UserRole? expectedRole,
    String? authProvider,
    required String fallbackMessage,
  }) async {
    if (data is! Map) {
      throw ApiException(message: fallbackMessage);
    }
    final body = Map<String, dynamic>.from(data);
    if (body['success'] != true) {
      final serverMessage =
          _nonEmpty(body['error']) ?? _nonEmpty(body['message']);
      throw ApiException(
        message: serverMessage ?? fallbackMessage,
        type: ApiErrorType.badRequest,
      );
    }

    final user = body['user'];
    if (user is! Map) {
      throw const ApiException(message: 'Unexpected response from the server.');
    }
    final role = UserRole.tryParse(_nonEmpty(body['role'])) ?? expectedRole;
    if (role == null) {
      throw const ApiException(message: 'Unexpected response from the server.');
    }
    final token = _nonEmpty(body['appToken']);
    if (token == null) {
      throw const ApiException(
        message: 'The server did not return a session. Please try again.',
      );
    }

    final session = AuthSession(
      userId: _nonEmpty(user['id']) ?? _nonEmpty(user['_id']) ?? '',
      name: _nonEmpty(user['name']) ?? 'User',
      email: _nonEmpty(user['email']) ?? '',
      role: role,
      authProvider: authProvider ?? _nonEmpty(user['provider']) ?? 'LOCAL',
      profileImageUrl:
          _nonEmpty(body['profileImageUrl']) ??
          _nonEmpty(user['profileImageUrl']) ??
          '',
    );

    // Two independent secure-storage writes: run them together so sign-in
    // navigation is not delayed by serializing both platform calls.
    await Future.wait([tokenStore.write(token), sessionStore.write(session)]);
    return session;
  }

  static String? _nonEmpty(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    api: ref.watch(apiClientProvider),
    tokenStore: ref.watch(tokenStoreProvider),
    sessionStore: ref.watch(sessionStoreProvider),
    googleSignIn: ref.watch(googleSignInServiceProvider),
  );
});
