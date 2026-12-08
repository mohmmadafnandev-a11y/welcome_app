import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Runtime configuration, provided through `--dart-define` so that no secrets
/// or project identifiers are ever committed.
///
/// Required defines:
/// FIREBASE_API_KEY, FIREBASE_APP_ID, FIREBASE_MESSAGING_SENDER_ID,
/// FIREBASE_PROJECT_ID, SUPABASE_URL, SUPABASE_ANON_KEY
/// Optional: FIREBASE_STORAGE_BUCKET, GOOGLE_WEB_CLIENT_ID
@immutable
class AppEnvironment {
  const AppEnvironment({
    required this.firebaseOptions,
    required this.supabaseUrl,
    required this.supabaseKey,
    required this.googleServerClientId,
    this.initializationError,
  });

  factory AppEnvironment.fromEnvironment() {
    const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
    const appId = String.fromEnvironment('FIREBASE_APP_ID');
    const senderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const storageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
    const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const supabaseKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    const googleClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

    final firebaseReady =
        apiKey.isNotEmpty &&
        appId.isNotEmpty &&
        senderId.isNotEmpty &&
        projectId.isNotEmpty;

    return AppEnvironment(
      firebaseOptions: firebaseReady
          ? FirebaseOptions(
              apiKey: apiKey,
              appId: appId,
              messagingSenderId: senderId,
              projectId: projectId,
              storageBucket: storageBucket.isEmpty ? null : storageBucket,
            )
          : null,
      supabaseUrl: supabaseUrl,
      supabaseKey: supabaseKey,
      googleServerClientId: googleClientId,
    );
  }

  final FirebaseOptions? firebaseOptions;
  final String supabaseUrl;
  final String supabaseKey;
  final String googleServerClientId;
  final String? initializationError;

  bool get firebaseConfigured => firebaseOptions != null;

  bool get supabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;

  bool get googleConfigured => googleServerClientId.isNotEmpty;

  /// Both backends must be configured and initialized before auth can run.
  bool get ready =>
      firebaseConfigured && supabaseConfigured && initializationError == null;

  List<String> get missingConfiguration {
    final missing = <String>[];
    if (!firebaseConfigured) {
      missing.addAll([
        'FIREBASE_API_KEY',
        'FIREBASE_APP_ID',
        'FIREBASE_MESSAGING_SENDER_ID',
        'FIREBASE_PROJECT_ID',
      ]);
    }
    if (!supabaseConfigured) {
      missing.addAll(['SUPABASE_URL', 'SUPABASE_ANON_KEY']);
    }
    return missing;
  }

  AppEnvironment copyWithInitializationError(String error) {
    return AppEnvironment(
      firebaseOptions: firebaseOptions,
      supabaseUrl: supabaseUrl,
      supabaseKey: supabaseKey,
      googleServerClientId: googleServerClientId,
      initializationError: error,
    );
  }
}
