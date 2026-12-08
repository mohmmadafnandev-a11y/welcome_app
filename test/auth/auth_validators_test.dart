import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/features/auth/domain/auth_validators.dart';

void main() {
  group('email', () {
    test('rejects empty and malformed values', () {
      expect(validateEmail(''), 'Enter your email address.');
      expect(validateEmail('not-an-email'), 'Enter a valid email address.');
      expect(validateEmail('a@b'), 'Enter a valid email address.');
    });

    test('accepts a normal address', () {
      expect(validateEmail('creator@stillcraft.studio'), isNull);
    });
  });

  group('password', () {
    test('requires at least eight characters', () {
      expect(validatePassword(''), 'Enter a password.');
      expect(validatePassword('short'), 'Use at least 8 characters.');
      expect(validatePassword('longenough'), isNull);
    });
  });

  test('confirmation must match', () {
    expect(validateConfirmPassword('', 'longenough'), 'Confirm your password.');
    expect(
      validateConfirmPassword('different', 'longenough'),
      'Passwords do not match.',
    );
    expect(validateConfirmPassword('longenough', 'longenough'), isNull);
  });

  test('full name must be meaningful', () {
    expect(validateFullName(''), 'Enter your full name.');
    expect(validateFullName(' A '), 'Enter your full name.');
    expect(validateFullName('Alex Mercer'), isNull);
  });
}
