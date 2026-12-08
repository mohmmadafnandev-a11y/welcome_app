import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/misc.dart' show Override;
import 'package:stillcraft/app/stillcraft_app.dart';
import 'package:stillcraft/core/config/app_environment.dart';
import 'package:stillcraft/core/config/failures.dart';
import 'package:stillcraft/services/auth/auth_providers.dart';
import 'package:stillcraft/services/auth/auth_service.dart';
import 'package:stillcraft/services/profile/profile_providers.dart';
import 'package:stillcraft/services/profile/profile_service.dart';

AppEnvironment testEnvironment() {
  return const AppEnvironment(
    firebaseOptions: FirebaseOptions(
      apiKey: 'test-api-key',
      appId: 'test-app-id',
      messagingSenderId: 'test-sender',
      projectId: 'test-project',
    ),
    supabaseUrl: 'https://test.supabase.co',
    supabaseKey: 'test-publishable-key',
    googleServerClientId: 'test-google-client',
  );
}

AuthUser testUser({
  String uid = 'firebase-uid-1',
  String email = 'creator@stillcraft.studio',
  String displayName = 'Alex Mercer',
  bool verified = true,
  String providerId = 'password',
}) {
  return AuthUser(
    uid: uid,
    email: email,
    displayName: displayName,
    emailVerified: verified,
    providerId: providerId,
  );
}

UserProfile testProfile({
  String uid = 'firebase-uid-1',
  String fullName = 'Alex Mercer',
  String email = 'creator@stillcraft.studio',
  bool termsAccepted = true,
}) {
  return UserProfile(
    uid: uid,
    fullName: fullName,
    email: email,
    provider: 'password',
    emailVerified: true,
    termsAccepted: termsAccepted,
    termsVersion: termsAccepted ? '1.0' : null,
    termsAcceptedAt: termsAccepted ? DateTime(2026, 12, 1) : null,
    createdAt: DateTime(2026, 11, 1),
  );
}

class FakeAuthService implements AuthService {
  FakeAuthService({AuthUser? user}) {
    _user = user;
  }

  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();
  AuthUser? _user;

  int signInCalls = 0;
  int registerCalls = 0;
  int googleCalls = 0;
  int verificationCalls = 0;
  int resetCalls = 0;
  int signOutCalls = 0;
  int reloadCalls = 0;

  AuthFailure? failNext;
  bool verifyOnReload = false;

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield _user;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => _user;

  void emit(AuthUser? user) {
    _user = user;
    _controller.add(user);
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    if (failNext != null) {
      final failure = failNext!;
      failNext = null;
      throw failure;
    }
    final user = testUser(email: email);
    emit(user);
    return user;
  }

  @override
  Future<AuthUser> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    registerCalls++;
    if (failNext != null) {
      final failure = failNext!;
      failNext = null;
      throw failure;
    }
    final user = testUser(email: email, displayName: fullName, verified: false);
    emit(user);
    return user;
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    googleCalls++;
    final user = testUser(
      uid: 'google-uid',
      displayName: 'Google Creator',
      providerId: 'google.com',
    );
    emit(user);
    return user;
  }

  @override
  Future<void> sendEmailVerification() async {
    verificationCalls++;
  }

  @override
  Future<AuthUser?> reloadUser() async {
    reloadCalls++;
    final current = _user;
    if (current == null) return null;
    final updated = AuthUser(
      uid: current.uid,
      email: current.email,
      displayName: current.displayName,
      emailVerified: verifyOnReload ? true : current.emailVerified,
      providerId: current.providerId,
    );
    _user = updated;
    return updated;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    resetCalls++;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    emit(null);
  }
}

class FakeProfileService implements ProfileService {
  FakeProfileService({List<UserProfile> profiles = const []}) {
    for (final profile in profiles) {
      _profiles[profile.uid] = profile;
    }
  }

  final Map<String, UserProfile> _profiles = {};
  int ensureCalls = 0;
  int acceptCalls = 0;
  ProfileFailure? failNext;

  Map<String, UserProfile> get profiles => Map.unmodifiable(_profiles);

  @override
  Future<UserProfile?> fetchProfile(String uid) async => _profiles[uid];

  @override
  Future<UserProfile> ensureProfile(AuthUser user) async {
    ensureCalls++;
    if (failNext != null) {
      final failure = failNext!;
      failNext = null;
      throw failure;
    }
    final existing = _profiles[user.uid];
    if (existing != null) return existing;
    final created = UserProfile(
      uid: user.uid,
      fullName: user.displayName,
      email: user.email,
      provider: user.providerId,
      emailVerified: user.emailVerified,
      termsAccepted: false,
      termsVersion: null,
      termsAcceptedAt: null,
      createdAt: DateTime(2026, 12, 1),
    );
    _profiles[user.uid] = created;
    return created;
  }

  @override
  Future<UserProfile> acceptTerms(String version) async {
    acceptCalls++;
    if (failNext != null) {
      final failure = failNext!;
      failNext = null;
      throw failure;
    }
    final entry = _profiles.entries.first;
    final updated = UserProfile(
      uid: entry.value.uid,
      fullName: entry.value.fullName,
      email: entry.value.email,
      provider: entry.value.provider,
      emailVerified: entry.value.emailVerified,
      termsAccepted: true,
      termsVersion: version,
      termsAcceptedAt: DateTime(2026, 12, 2),
      createdAt: entry.value.createdAt,
    );
    _profiles[entry.key] = updated;
    return updated;
  }
}

List<Override> testOverrides({
  required FakeAuthService auth,
  required FakeProfileService profile,
  AppEnvironment? environment,
}) {
  return [
    appEnvironmentProvider.overrideWithValue(environment ?? testEnvironment()),
    authServiceProvider.overrideWithValue(auth),
    profileServiceProvider.overrideWithValue(profile),
  ];
}

Widget buildTestApp({
  required FakeAuthService auth,
  required FakeProfileService profile,
  AppEnvironment? environment,
}) {
  return ProviderScope(
    overrides: testOverrides(
      auth: auth,
      profile: profile,
      environment: environment,
    ),
    child: const StillCraftApp(),
  );
}
