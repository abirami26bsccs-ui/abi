import '../../platform/storage/secure_session_storage.dart';

class StoredTokens {
  const StoredTokens({
    required this.accessToken,
    required this.refreshToken,
  });

  final String accessToken;
  final String refreshToken;
}

/// Persists only revocable session tokens through platform secure storage.
/// Passwords and server secrets are never stored on device.
class SessionStore {
  SessionStore({SecureSessionStorage? storage})
      : _storage = storage ?? const MethodChannelSecureSessionStorage();

  static const _accessTokenKey = 'selfcare_quest.access_token.v1';
  static const _refreshTokenKey = 'selfcare_quest.refresh_token.v1';

  final SecureSessionStorage _storage;

  Future<String?> readToken() => _storage.read(_accessTokenKey);

  Future<String?> readRefreshToken() => _storage.read(_refreshTokenKey);

  Future<StoredTokens?> readTokens() async {
    final accessToken = await _storage.read(_accessTokenKey);
    final refreshToken = await _storage.read(_refreshTokenKey);
    if (accessToken == null ||
        accessToken.isEmpty ||
        refreshToken == null ||
        refreshToken.isEmpty) {
      return null;
    }
    return StoredTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  Future<void> clearTokens() async {
    await _storage.delete(_accessTokenKey);
    await _storage.delete(_refreshTokenKey);
  }
}
