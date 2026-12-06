import 'package:shared_preferences/shared_preferences.dart';

class PendingLegalConsentStore {
  static const version = '2026-11-20';
  static String _key(String uid) => 'pending_legal_consent_$uid';

  Future<void> save(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key(uid), version)) {
      throw StateError('No se pudo guardar la aceptación temporal.');
    }
  }

  Future<bool> accepted(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key(uid)) == version;
  }

  Future<void> remove(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(uid));
  }
}
