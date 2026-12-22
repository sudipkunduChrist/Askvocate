import 'package:askvocate/features/auth/domain/auth_validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthValidators', () {
    test('name requires non-blank input', () {
      expect(AuthValidators.name(''), 'Name is required');
      expect(AuthValidators.name('   '), 'Name is required');
      expect(AuthValidators.name('Asha Rao'), isNull);
    });

    test('email matches the backend pattern', () {
      expect(AuthValidators.email(''), 'Email is required');
      expect(AuthValidators.email('not-an-email'), 'Please enter a valid email address');
      expect(AuthValidators.email('a@b'), 'Please enter a valid email address');
      expect(AuthValidators.email('asha@example.com'), isNull);
      expect(AuthValidators.email('  asha.rao+law@firm.co.in '), isNull);
    });

    test('login password only requires presence', () {
      expect(AuthValidators.loginPassword(''), 'Password is required');
      expect(AuthValidators.loginPassword('abc'), isNull);
    });

    test('new password enforces backend minimum length', () {
      expect(AuthValidators.newPassword(''), 'Password is required');
      expect(AuthValidators.newPassword('12345'), 'Password must be at least 6 characters');
      expect(AuthValidators.newPassword('123456'), isNull);
    });

    test('confirm password must be present and match', () {
      expect(AuthValidators.confirmPassword('', 'secret1'), 'Confirm password is required');
      expect(AuthValidators.confirmPassword('secret2', 'secret1'), 'Passwords do not match');
      expect(AuthValidators.confirmPassword('secret1', 'secret1'), isNull);
    });
  });
}
