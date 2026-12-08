import 'package:shared_preferences/shared_preferences.dart';

const String rememberMePrefsKey = 'stillcraft.remember_me';

/// Firebase keeps sessions by default. "Remember me" unchecked records a flag
/// so the next app launch clears the persisted Firebase session; this is the
/// only reliable behaviour Android offers without a custom token store.
class RememberMeStore {
  Future<bool> read() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(rememberMePrefsKey) ?? true;
  }

  Future<void> write(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(rememberMePrefsKey, value);
  }
}
