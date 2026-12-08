import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/failures.dart';
import '../auth/auth_providers.dart';
import '../auth/auth_service.dart';
import 'profile_service.dart';

final profileServiceProvider = Provider<ProfileService>((ref) {
  final environment = ref.watch(appEnvironmentProvider);
  if (!environment.ready) {
    return _UnavailableProfileService();
  }
  return SupabaseProfileService();
});

class _UnavailableProfileService implements ProfileService {
  @override
  Future<UserProfile?> fetchProfile(String uid) async => null;

  @override
  Future<UserProfile> ensureProfile(AuthUser user) async =>
      throw const ProfileFailure('Profile storage is not configured.');

  @override
  Future<UserProfile> acceptTerms(String version) async =>
      throw const ProfileFailure('Profile storage is not configured.');
}
