import 'package:firebase_auth/firebase_auth.dart';

/// Failure codes surfaced to the UI. Raw provider errors are never shown.
enum AuthFailureCode {
  invalidEmail,
  invalidCredentials,
  emailAlreadyInUse,
  weakPassword,
  userDisabled,
  tooManyRequests,
  network,
  cancelled,
  notConfigured,
  unverifiedEmail,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.code, this.message);

  final AuthFailureCode code;
  final String message;

  factory AuthFailure.fromFirebase(FirebaseAuthException exception) {
    switch (exception.code) {
      case 'invalid-email':
        return const AuthFailure(
          AuthFailureCode.invalidEmail,
          'Enter a valid email address.',
        );
      case 'user-disabled':
        return const AuthFailure(
          AuthFailureCode.userDisabled,
          'This account has been disabled. Contact support.',
        );
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return const AuthFailure(
          AuthFailureCode.invalidCredentials,
          'Email or password is incorrect.',
        );
      case 'email-already-in-use':
        return const AuthFailure(
          AuthFailureCode.emailAlreadyInUse,
          'An account already exists with this email.',
        );
      case 'weak-password':
        return const AuthFailure(
          AuthFailureCode.weakPassword,
          'Choose a stronger password of at least 8 characters.',
        );
      case 'too-many-requests':
        return const AuthFailure(
          AuthFailureCode.tooManyRequests,
          'Too many attempts. Please wait a moment and try again.',
        );
      case 'network-request-failed':
        return const AuthFailure(
          AuthFailureCode.network,
          'No connection. Check your network and try again.',
        );
      case 'operation-not-allowed':
        return const AuthFailure(
          AuthFailureCode.notConfigured,
          'This sign-in method is not enabled for the app.',
        );
      case 'requires-recent-login':
        return const AuthFailure(
          AuthFailureCode.unknown,
          'Please sign in again to continue.',
        );
      default:
        return const AuthFailure(
          AuthFailureCode.unknown,
          'Something went wrong. Please try again.',
        );
    }
  }

  static AuthFailure notConfigured() {
    return const AuthFailure(
      AuthFailureCode.notConfigured,
      'Authentication is not configured for this build.',
    );
  }

  @override
  String toString() => 'AuthFailure($code): $message';
}

class ProfileFailure implements Exception {
  const ProfileFailure(this.message);

  final String message;

  factory ProfileFailure.fromError(Object error) {
    return const ProfileFailure(
      'We could not sync your account profile. Please try again.',
    );
  }

  @override
  String toString() => message;
}
