import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stillcraft/core/config/failures.dart';

void main() {
  group('Firebase error mapping', () {
    AuthFailure map(String code) =>
        AuthFailure.fromFirebase(FirebaseAuthException(code: code));

    test('invalid credentials do not reveal account existence', () {
      expect(map('user-not-found').code, AuthFailureCode.invalidCredentials);
      expect(map('wrong-password').code, AuthFailureCode.invalidCredentials);
      expect(
        map('invalid-credential').code,
        AuthFailureCode.invalidCredentials,
      );
      expect(map('user-not-found').message, 'Email or password is incorrect.');
    });

    test('registration errors are separated', () {
      expect(
        map('email-already-in-use').code,
        AuthFailureCode.emailAlreadyInUse,
      );
      expect(map('weak-password').code, AuthFailureCode.weakPassword);
      expect(map('invalid-email').code, AuthFailureCode.invalidEmail);
    });

    test('operational errors map to safe messages', () {
      expect(map('network-request-failed').code, AuthFailureCode.network);
      expect(map('too-many-requests').code, AuthFailureCode.tooManyRequests);
      expect(map('user-disabled').code, AuthFailureCode.userDisabled);
      expect(map('operation-not-allowed').code, AuthFailureCode.notConfigured);
      expect(map('something-unexpected').code, AuthFailureCode.unknown);
    });
  });
}
