import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/auth_session.dart';

/// Persistent storage for the signed-in user's profile details.
///
/// Stored in secure storage alongside the token so personal details never sit
/// in plain SharedPreferences. The session token itself lives in TokenStore.
abstract interface class SessionStore {
  Future<AuthSession?> read();
  Future<void> write(AuthSession session);
  Future<void> clear();
}

class SecureSessionStore implements SessionStore {
  const SecureSessionStore([this._storage = const FlutterSecureStorage()]);

  static const _key = 'askvocate_session_user';
  final FlutterSecureStorage _storage;

  @override
  Future<AuthSession?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return AuthSession.fromJson(decoded);
    } catch (_) {
      // Corrupted or legacy data — drop it so the user signs in cleanly.
      await _storage.delete(key: _key);
      return null;
    }
  }

  @override
  Future<void> write(AuthSession session) {
    return _storage.write(key: _key, value: jsonEncode(session.toJson()));
  }

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// Test/development double.
class InMemorySessionStore implements SessionStore {
  InMemorySessionStore([this._session]);

  AuthSession? _session;

  AuthSession? get value => _session;

  @override
  Future<AuthSession?> read() async => _session;

  @override
  Future<void> write(AuthSession session) async => _session = session;

  @override
  Future<void> clear() async => _session = null;
}

final sessionStoreProvider = Provider<SessionStore>((ref) {
  return const SecureSessionStore();
});
