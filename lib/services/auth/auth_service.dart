import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/config/app_environment.dart';
import '../../core/config/failures.dart';

/// Backend-agnostic authenticated user.
class AuthUser {
  const AuthUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.emailVerified,
    required this.providerId,
  });

  final String uid;
  final String email;
  final String displayName;
  final bool emailVerified;
  final String providerId;

  bool get isGoogle => providerId == 'google.com';

  String get initials {
    final source = displayName.trim().isNotEmpty
        ? displayName.trim()
        : email.trim();
    if (source.isEmpty) return '?';
    final parts = source.split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return (parts[0][0] + parts[1][0]).toUpperCase();
    }
    return source[0].toUpperCase();
  }
}

/// Authentication authority abstraction. Firebase is the only implementation,
/// but screens and routing depend on this interface so tests can use fakes.
abstract class AuthService {
  Stream<AuthUser?> authStateChanges();

  AuthUser? get currentUser;

  Future<AuthUser> signIn({required String email, required String password});

  Future<AuthUser> register({
    required String fullName,
    required String email,
    required String password,
  });

  Future<AuthUser> signInWithGoogle();

  Future<void> sendEmailVerification();

  Future<AuthUser?> reloadUser();

  Future<void> sendPasswordReset(String email);

  Future<void> signOut();
}

class FirebaseAuthService implements AuthService {
  FirebaseAuthService(this._environment);

  final AppEnvironment _environment;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  Future<void>? _googleInitialization;
  bool _googleInitialized = false;

  @override
  Stream<AuthUser?> authStateChanges() {
    return _auth.userChanges().map(_mapUser);
  }

  @override
  AuthUser? get currentUser => _mapUser(_auth.currentUser);

  AuthUser? _mapUser(User? user) {
    if (user == null) return null;
    final provider = user.providerData.isNotEmpty
        ? user.providerData.first.providerId
        : 'password';
    return AuthUser(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName ?? '',
      emailVerified: user.emailVerified,
      providerId: provider,
    );
  }

  /// Supabase third-party auth needs the `role: authenticated` custom claim on
  /// the Firebase ID token. Force one refresh after sign-in/verification so a
  /// claim set by a blocking function or admin script is picked up without a
  /// relaunch. A refresh failure never turns a successful sign-in into an
  /// error; the next request retries.
  Future<void> _refreshIdTokenBestEffort(User? user) async {
    if (user == null) return;
    try {
      await user.getIdToken(true);
    } catch (_) {
      // Offline or revoked token: Firebase surfaces the real error on use.
    }
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await _refreshIdTokenBestEffort(credential.user);
      return _requireUser(credential.user);
    } on FirebaseAuthException catch (error) {
      throw AuthFailure.fromFirebase(error);
    }
  }

  @override
  Future<AuthUser> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final rawUser = credential.user;
      if (rawUser == null) {
        throw const AuthFailure(
          AuthFailureCode.unknown,
          'Authentication did not return a user.',
        );
      }
      final user = _mapUser(rawUser)!;
      await rawUser.updateDisplayName(fullName.trim());
      await rawUser.sendEmailVerification();
      await rawUser.reload();
      await _refreshIdTokenBestEffort(_auth.currentUser);
      return _mapUser(_auth.currentUser) ?? user;
    } on FirebaseAuthException catch (error) {
      throw AuthFailure.fromFirebase(error);
    }
  }

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    if (!_environment.googleConfigured) {
      throw const AuthFailure(
        AuthFailureCode.notConfigured,
        'Google sign-in is not configured for this build.',
      );
    }
    _googleInitialization ??= GoogleSignIn.instance.initialize(
      serverClientId: _environment.googleServerClientId,
    );
    await _googleInitialization;
    _googleInitialized = true;
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    await _ensureGoogleInitialized();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AuthFailure(
          AuthFailureCode.unknown,
          'Google did not return an identity token. Check the OAuth configuration.',
        );
      }
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final userCredential = await _auth.signInWithCredential(credential);
      final rawUser = userCredential.user;
      if (rawUser == null) {
        throw const AuthFailure(
          AuthFailureCode.unknown,
          'Authentication did not return a user.',
        );
      }
      final user = _mapUser(rawUser)!;
      if ((rawUser.displayName ?? '').trim().isEmpty &&
          (account.displayName ?? '').trim().isNotEmpty) {
        await rawUser.updateDisplayName(account.displayName);
      }
      await _refreshIdTokenBestEffort(_auth.currentUser);
      return _mapUser(_auth.currentUser) ?? user;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthFailure(
          AuthFailureCode.cancelled,
          'Google sign-in was cancelled.',
        );
      }
      throw const AuthFailure(
        AuthFailureCode.unknown,
        'Google sign-in could not be completed. Please try again.',
      );
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException catch (error) {
      throw AuthFailure.fromFirebase(error);
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthFailure(
        AuthFailureCode.unverifiedEmail,
        'Sign in again to request a new verification email.',
      );
    }
    try {
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (error) {
      throw AuthFailure.fromFirebase(error);
    }
  }

  @override
  Future<AuthUser?> reloadUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    await user.reload();
    await _refreshIdTokenBestEffort(_auth.currentUser);
    return _mapUser(_auth.currentUser);
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      // Never reveal whether an account exists for an arbitrary address.
      if (error.code == 'user-not-found') {
        return;
      }
      throw AuthFailure.fromFirebase(error);
    }
  }

  @override
  Future<void> signOut() async {
    if (_googleInitialized) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Google sign-out failures must not block Firebase sign-out.
      }
    }
    await _auth.signOut();
  }

  AuthUser _requireUser(User? user) {
    if (user == null) {
      throw const AuthFailure(
        AuthFailureCode.unknown,
        'Authentication did not return a user.',
      );
    }
    return _mapUser(user)!;
  }
}
