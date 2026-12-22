/// Account roles recognised by the backend.
enum UserRole {
  client('CLIENT'),
  lawyerFresher('LAWYER_FRESHER'),
  lawyerExperienced('LAWYER_EXPERIENCED');

  const UserRole(this.wireValue);

  /// Value used by the Spring Boot API and stored with the session.
  final String wireValue;

  bool get isLawyer => this != UserRole.client;

  String get accountLabel => switch (this) {
        UserRole.client => 'Client Account',
        UserRole.lawyerFresher => 'Fresher Lawyer Account',
        UserRole.lawyerExperienced => 'Experienced Lawyer Account',
      };

  static UserRole? tryParse(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return switch (value.trim().toUpperCase()) {
      'CLIENT' => UserRole.client,
      'LAWYER_FRESHER' => UserRole.lawyerFresher,
      'LAWYER_EXPERIENCED' => UserRole.lawyerExperienced,
      _ => null,
    };
  }
}
