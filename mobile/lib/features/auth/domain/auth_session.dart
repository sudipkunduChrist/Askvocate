import 'package:flutter/foundation.dart';

import 'user_role.dart';

/// Signed-in account details persisted locally.
///
/// The opaque app token is deliberately kept out of this model — it lives only
/// in secure storage via `TokenStore`. Backend-only fields such as
/// `passwordHash` are never parsed or stored.
@immutable
class AuthSession {
  const AuthSession({
    required this.userId,
    required this.name,
    required this.email,
    required this.role,
    this.authProvider = 'LOCAL',
    this.profileImageUrl = '',
  });

  final String userId;
  final String name;
  final String email;
  final UserRole role;
  final String authProvider;
  final String profileImageUrl;

  bool get isGoogleAccount => authProvider.toUpperCase() == 'GOOGLE';

  AuthSession copyWith({
    String? userId,
    String? name,
    String? email,
    UserRole? role,
    String? authProvider,
    String? profileImageUrl,
  }) {
    return AuthSession(
      userId: userId ?? this.userId,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      authProvider: authProvider ?? this.authProvider,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
    );
  }

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'name': name,
        'email': email,
        'role': role.wireValue,
        'authProvider': authProvider,
        'profileImageUrl': profileImageUrl,
      };

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final role = UserRole.tryParse(json['role'] as String?);
    if (role == null) {
      throw const FormatException('Unknown account role');
    }
    return AuthSession(
      userId: (json['userId'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'User',
      email: (json['email'] as String?) ?? '',
      role: role,
      authProvider: (json['authProvider'] as String?) ?? 'LOCAL',
      profileImageUrl: (json['profileImageUrl'] as String?) ?? '',
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AuthSession &&
            other.userId == userId &&
            other.name == name &&
            other.email == email &&
            other.role == role &&
            other.authProvider == authProvider &&
            other.profileImageUrl == profileImageUrl;
  }

  @override
  int get hashCode => Object.hash(
        userId,
        name,
        email,
        role,
        authProvider,
        profileImageUrl,
      );
}
