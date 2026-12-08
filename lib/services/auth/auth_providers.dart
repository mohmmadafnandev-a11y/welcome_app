import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_environment.dart';
import '../../core/config/failures.dart';
import 'auth_service.dart';

final appEnvironmentProvider = Provider<AppEnvironment>(
  (ref) => AppEnvironment.fromEnvironment(),
);

final authServiceProvider = Provider<AuthService>((ref) {
  final environment = ref.watch(appEnvironmentProvider);
  if (!environment.ready) {
    return _UnavailableAuthService();
  }
  return FirebaseAuthService(environment);
});

/// Emits the current Firebase user, including profile and verification changes.
final authStateProvider = StreamProvider<AuthUser?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges();
});

class _UnavailableAuthService implements AuthService {
  @override
  Stream<AuthUser?> authStateChanges() => Stream<AuthUser?>.value(null);

  @override
  AuthUser? get currentUser => null;

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async => throw AuthFailure.notConfigured();

  @override
  Future<AuthUser> register({
    required String fullName,
    required String email,
    required String password,
  }) async => throw AuthFailure.notConfigured();

  @override
  Future<AuthUser> signInWithGoogle() async =>
      throw AuthFailure.notConfigured();

  @override
  Future<void> sendEmailVerification() async =>
      throw AuthFailure.notConfigured();

  @override
  Future<AuthUser?> reloadUser() async => null;

  @override
  Future<void> sendPasswordReset(String email) async =>
      throw AuthFailure.notConfigured();

  @override
  Future<void> signOut() async {}
}
