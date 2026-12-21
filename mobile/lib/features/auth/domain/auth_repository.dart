import 'auth_session.dart';
import 'user_role.dart';

/// Result of checking the cached session against `GET /api/users/session`.
enum SessionValidation {
  /// Server confirmed the session and account still exist.
  valid,

  /// Server rejected the session (expired, revoked or account missing).
  invalid,

  /// Server could not be reached — the cached session is kept.
  unavailable,
}

/// Auth contract used by the UI layer. Implemented against the Spring Boot API.
abstract interface class AuthRepository {
  Future<AuthSession> signIn({
    required String email,
    required String password,
  });

  Future<AuthSession> signUpClient({
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  });

  Future<AuthSession> signUpLawyer({
    required UserRole role,
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  });

  /// Runs the Google account picker and exchanges the ID token with the
  /// backend. Returns `null` when the user cancels the picker.
  Future<AuthSession?> signInWithGoogle({UserRole? targetRole});

  Future<SessionValidation> validateSession();

  Future<void> signOut();
}
