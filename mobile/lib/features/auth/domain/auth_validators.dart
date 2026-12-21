/// Client-side validation mirroring the backend DTO constraints so users get
/// instant feedback without a round-trip.
abstract final class AuthValidators {
  /// Same expression as the backend `@Email` annotations.
  static final _emailPattern = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  static String? name(String value) {
    return value.trim().isEmpty ? 'Name is required' : null;
  }

  static String? email(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return 'Email is required';
    if (!_emailPattern.hasMatch(trimmed)) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  /// Sign-in only checks presence, matching the legacy app.
  static String? loginPassword(String value) {
    return value.isEmpty ? 'Password is required' : null;
  }

  static String? newPassword(String value) {
    if (value.isEmpty) return 'Password is required';
    if (value.length < 6) return 'Password must be at least 6 characters';
    return null;
  }

  static String? confirmPassword(String value, String password) {
    if (value.isEmpty) return 'Confirm password is required';
    if (value != password) return 'Passwords do not match';
    return null;
  }
}
