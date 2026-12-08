import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_environment.dart';
import '../core/config/remember_me.dart';

/// Initializes Firebase and Supabase when configuration is present.
///
/// Missing configuration is never fabricated: the returned environment reports
/// what is missing and the app shows a setup screen instead of fake auth.
Future<AppEnvironment> bootstrapApp({RememberMeStore? rememberMeStore}) async {
  final environment = AppEnvironment.fromEnvironment();
  if (!environment.firebaseConfigured) {
    return environment;
  }

  try {
    await Firebase.initializeApp(options: environment.firebaseOptions);

    if (environment.supabaseConfigured) {
      await Supabase.initialize(
        url: environment.supabaseUrl,
        publishableKey: environment.supabaseKey,
        accessToken: _firebaseIdToken,
      );
    }
  } catch (error) {
    return environment.copyWithInitializationError(
      'Backend initialization failed. Check the Firebase and Supabase settings.',
    );
  }

  try {
    final remember = rememberMeStore ?? RememberMeStore();
    final shouldRemember = await remember.read();
    if (!shouldRemember && FirebaseAuth.instance.currentUser != null) {
      await FirebaseAuth.instance.signOut();
    }
  } catch (_) {
    // A preference read failure must not prevent the app from starting.
  }

  return environment;
}

/// Supabase Third-Party Auth: every request carries a verified Firebase ID
/// token. The Supabase project must have Firebase configured as a third-party
/// auth provider; RLS then evaluates the JWT `sub` claim.
Future<String?> _firebaseIdToken() async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return null;
  try {
    return await user.getIdToken();
  } catch (_) {
    return null;
  }
}

/// Kept for documentation/tests: confirms Firebase options were provided.
bool hasFirebaseOptions(AppEnvironment environment) =>
    environment.firebaseOptions != null &&
    environment.firebaseOptions?.projectId.isNotEmpty == true;
