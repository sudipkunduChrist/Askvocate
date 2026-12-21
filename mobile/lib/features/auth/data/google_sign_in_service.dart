import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/config/app_config.dart';

/// User-facing failure raised by the Google account picker.
class GoogleSignInFailure implements Exception {
  const GoogleSignInFailure(this.message);

  final String message;

  @override
  String toString() => 'GoogleSignInFailure: $message';
}

/// Platform sign-in boundary, kept behind an interface so it can be faked in
/// tests and swapped per platform (Android Credential Manager today, native
/// Google Sign-In on iOS later).
abstract interface class GoogleSignInService {
  /// Returns a Google ID token, or `null` if the user closed the picker.
  Future<String?> getIdToken();

  /// Clears the cached Google credential so the picker appears next time.
  Future<void> signOut();
}

class GoogleSignInServiceImpl implements GoogleSignInService {
  GoogleSignInServiceImpl({GoogleSignIn? client})
      : _client = client ?? GoogleSignIn.instance;

  final GoogleSignIn _client;
  Future<void>? _initialization;

  Future<void> _ensureInitialized() {
    return _initialization ??= _client.initialize(
      serverClientId: AppConfig.googleWebClientId,
    );
  }

  @override
  Future<String?> getIdToken() async {
    if (AppConfig.googleWebClientId.isEmpty) {
      throw const GoogleSignInFailure(
        'Google sign-in is not configured in this build.',
      );
    }
    try {
      await _ensureInitialized();
    } catch (_) {
      _initialization = null;
      throw const GoogleSignInFailure(
        'Google sign-in could not start. Please try again.',
      );
    }

    try {
      final account = await _client.authenticate();
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) {
        throw const GoogleSignInFailure('Google sign-in returned no token.');
      }
      return token;
    } on GoogleSignInException catch (error) {
      switch (error.code) {
        case GoogleSignInExceptionCode.canceled:
          return null;
        case GoogleSignInExceptionCode.interrupted:
          throw const GoogleSignInFailure(
            'Google sign-in was interrupted. Please try again.',
          );
        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          throw const GoogleSignInFailure(
            'Google sign-in is not set up correctly for this build.',
          );
        case GoogleSignInExceptionCode.uiUnavailable:
          throw const GoogleSignInFailure(
            'Google sign-in could not open. Please try again.',
          );
        default:
          throw const GoogleSignInFailure(
            'Google sign-in failed. Please try again.',
          );
      }
    }
  }

  @override
  Future<void> signOut() async {
    if (_initialization == null) return;
    try {
      await _initialization;
      await _client.signOut();
    } catch (_) {
      // Best-effort: local credentials are already cleared.
    }
  }
}

final googleSignInServiceProvider = Provider<GoogleSignInService>((ref) {
  return GoogleSignInServiceImpl();
});
