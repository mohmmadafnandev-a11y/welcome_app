import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show PostgrestException, Supabase, SupabaseClient;

import '../../core/config/failures.dart';
import '../auth/auth_service.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.provider,
    required this.emailVerified,
    required this.termsAccepted,
    required this.termsVersion,
    required this.termsAcceptedAt,
    required this.createdAt,
  });

  final String uid;
  final String fullName;
  final String email;
  final String provider;
  final bool emailVerified;
  final bool termsAccepted;
  final String? termsVersion;
  final DateTime? termsAcceptedAt;
  final DateTime? createdAt;

  bool get usesGoogle => provider == 'google.com';

  String get initials {
    final source = fullName.trim().isNotEmpty ? fullName.trim() : email.trim();
    if (source.isEmpty) return '?';
    final parts = source.split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return (parts[0][0] + parts[1][0]).toUpperCase();
    }
    return source[0].toUpperCase();
  }

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      uid: map['firebase_uid'] as String,
      fullName: (map['full_name'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      provider: (map['provider'] as String?) ?? 'password',
      emailVerified: (map['email_verified'] as bool?) ?? false,
      termsAccepted: (map['terms_accepted'] as bool?) ?? false,
      termsVersion: map['terms_version'] as String?,
      termsAcceptedAt: _parseDate(map['terms_accepted_at']),
      createdAt: _parseDate(map['created_at']),
    );
  }

  static DateTime? _parseDate(Object? value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }

  UserProfile copyWith({bool? emailVerified, String? email}) {
    return UserProfile(
      uid: uid,
      fullName: fullName,
      email: email ?? this.email,
      provider: provider,
      emailVerified: emailVerified ?? this.emailVerified,
      termsAccepted: termsAccepted,
      termsVersion: termsVersion,
      termsAcceptedAt: termsAcceptedAt,
      createdAt: createdAt,
    );
  }
}

abstract class ProfileService {
  Future<UserProfile?> fetchProfile(String uid);

  /// Creates the profile if it does not exist. Idempotent: repeated calls must
  /// never create duplicates (backed by the primary key on firebase_uid).
  Future<UserProfile> ensureProfile(AuthUser user);

  Future<UserProfile> acceptTerms(String version);
}

class SupabaseProfileService implements ProfileService {
  SupabaseProfileService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  @override
  Future<UserProfile?> fetchProfile(String uid) async {
    try {
      final row = await _client
          .from('profiles')
          .select()
          .eq('firebase_uid', uid)
          .maybeSingle();
      if (row == null) return null;
      return UserProfile.fromMap(row);
    } on PostgrestException catch (error) {
      throw ProfileFailure(_messageFor(error));
    } catch (_) {
      throw const ProfileFailure(
        'We could not load your account profile. Check your connection.',
      );
    }
  }

  @override
  Future<UserProfile> ensureProfile(AuthUser user) async {
    final existing = await fetchProfile(user.uid);
    if (existing != null) {
      if (existing.emailVerified != user.emailVerified ||
          existing.email != user.email) {
        try {
          await _client
              .from('profiles')
              .update({
                'email_verified': user.emailVerified,
                'email': user.email,
              })
              .eq('firebase_uid', user.uid);
        } catch (_) {
          // A sync failure must not block sign-in; the next session retries.
        }
        return existing.copyWith(
          emailVerified: user.emailVerified,
          email: user.email,
        );
      }
      return existing;
    }

    try {
      await _client
          .from('profiles')
          .upsert(
            {
              'firebase_uid': user.uid,
              'full_name': user.displayName.trim().isEmpty
                  ? user.email.split('@').first
                  : user.displayName.trim(),
              'email': user.email,
              'provider': user.providerId,
              'email_verified': user.emailVerified,
            },
            onConflict: 'firebase_uid',
            ignoreDuplicates: true,
          );
    } on PostgrestException catch (error) {
      throw ProfileFailure(_messageFor(error));
    } catch (_) {
      throw const ProfileFailure(
        'We could not create your account profile. Check your connection.',
      );
    }

    final created = await fetchProfile(user.uid);
    if (created == null) {
      throw const ProfileFailure(
        'Your account profile could not be verified. Please try again.',
      );
    }
    return created;
  }

  @override
  Future<UserProfile> acceptTerms(String version) async {
    try {
      final row = await _client
          .from('profiles')
          .update({
            'terms_accepted': true,
            'terms_version': version,
            'terms_accepted_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('firebase_uid', _requireCurrentUid())
          .select()
          .maybeSingle();
      if (row == null) {
        throw const ProfileFailure(
          'Your account profile could not be updated. Please try again.',
        );
      }
      return UserProfile.fromMap(row);
    } on PostgrestException catch (error) {
      throw ProfileFailure(_messageFor(error));
    } catch (error) {
      if (error is ProfileFailure) rethrow;
      throw const ProfileFailure(
        'We could not save your acceptance. Check your connection.',
      );
    }
  }

  String _requireCurrentUid() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw const ProfileFailure('Your session has expired. Sign in again.');
    }
    return uid;
  }

  String _messageFor(PostgrestException error) {
    if (error.code == 'PGRST301' || error.code == '42501') {
      return 'You do not have access to this profile.';
    }
    return 'We could not sync your account profile. Please try again.';
  }
}
