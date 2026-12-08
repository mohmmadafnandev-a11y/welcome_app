import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/failures.dart';
import '../../../services/auth/auth_providers.dart';
import '../../../services/auth/auth_service.dart';
import '../../../services/profile/profile_providers.dart';
import '../../../services/profile/profile_service.dart';
import '../../legal/legal_content.dart';

enum AuthStage {
  setupRequired,
  loading,
  signedOut,
  unverified,
  needsTerms,
  ready,
  error,
}

class AuthFlowState {
  const AuthFlowState({
    required this.stage,
    this.user,
    this.profile,
    this.errorMessage,
  });

  final AuthStage stage;
  final AuthUser? user;
  final UserProfile? profile;
  final String? errorMessage;

  bool get isLoading => stage == AuthStage.loading;

  AuthFlowState copyWith({
    AuthStage? stage,
    AuthUser? user,
    UserProfile? profile,
    String? errorMessage,
  }) {
    return AuthFlowState(
      stage: stage ?? this.stage,
      user: user ?? this.user,
      profile: profile ?? this.profile,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

final sessionProfileProvider = FutureProvider<UserProfile?>((ref) async {
  final user = ref.watch(authStateProvider).value;
  if (user == null || !user.emailVerified) return null;
  return ref.watch(profileServiceProvider).ensureProfile(user);
});

final authFlowProvider = Provider<AuthFlowState>((ref) {
  final environment = ref.watch(appEnvironmentProvider);

  if (!environment.ready) {
    return AuthFlowState(
      stage: AuthStage.setupRequired,
      errorMessage: environment.initializationError,
    );
  }

  final auth = ref.watch(authStateProvider);
  if (auth.isLoading) {
    return const AuthFlowState(stage: AuthStage.loading);
  }
  if (auth.hasError) {
    return const AuthFlowState(
      stage: AuthStage.error,
      errorMessage: 'We could not check your session. Please try again.',
    );
  }

  final user = auth.value;
  if (user == null) {
    return const AuthFlowState(stage: AuthStage.signedOut);
  }
  if (!user.emailVerified) {
    return AuthFlowState(stage: AuthStage.unverified, user: user);
  }

  final profile = ref.watch(sessionProfileProvider);
  if (profile.isLoading) {
    return AuthFlowState(stage: AuthStage.loading, user: user);
  }
  if (profile.hasError) {
    final error = profile.error;
    return AuthFlowState(
      stage: AuthStage.error,
      user: user,
      errorMessage: error is ProfileFailure
          ? error.message
          : 'We could not load your profile. Please try again.',
    );
  }

  final value = profile.value;
  if (value == null) {
    return AuthFlowState(stage: AuthStage.needsTerms, user: user);
  }
  if (!value.termsAccepted) {
    return AuthFlowState(
      stage: AuthStage.needsTerms,
      user: user,
      profile: value,
    );
  }
  return AuthFlowState(stage: AuthStage.ready, user: user, profile: value);
});

class AccountController {
  AccountController(this._ref);

  final Ref _ref;

  Future<void> acceptTerms() async {
    await _ref.read(profileServiceProvider).acceptTerms(termsVersion);
    _ref.invalidate(sessionProfileProvider);
  }

  Future<void> refreshVerification() async {
    await _ref.read(authServiceProvider).reloadUser();
    _ref.invalidate(authStateProvider);
  }

  Future<void> signOut() => _ref.read(authServiceProvider).signOut();

  Future<void> retrySession() async {
    _ref.invalidate(authStateProvider);
    _ref.invalidate(sessionProfileProvider);
  }
}

final accountControllerProvider = Provider<AccountController>(
  (ref) => AccountController(ref),
);
