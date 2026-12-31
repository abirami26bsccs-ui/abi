import 'package:shared_preferences/shared_preferences.dart';

/// Persists the API session bearer token on the device.
///
/// For production store releases, back this interface with platform secure
/// storage (Keychain / Keystore) after generating native platform wrappers.
class SessionStore {
  static const _tokenKey = 'selfcare_quest.auth_token.v1';

  Future<String?> readToken() async {
    final preferences = await SharedPreferences.getInstance();
    final token = preferences.getString(_tokenKey);
    if (token == null || token.isEmpty) return null;
    return token;
  }

  Future<void> saveToken(String token) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(_tokenKey, token);
    if (!saved) {
      throw StateError('Could not save authentication session on this device.');
    }
  }

  Future<void> clearToken() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_tokenKey);
  }
}
