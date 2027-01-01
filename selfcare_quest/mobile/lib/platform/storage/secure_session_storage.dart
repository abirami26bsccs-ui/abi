import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Platform-appropriate secure key-value storage contract.
///
/// Implementations must store secrets using OS-protected storage (Android
/// Keystore / EncryptedSharedPreferences, iOS Keychain Services), never in
/// plaintext `SharedPreferences` or log output.
abstract interface class SecureSessionStorage {
  Future<String?> read(String key);

  Future<void> write({required String key, required String value});

  Future<void> delete(String key);
}

class FlutterSecureSessionStorage implements SecureSessionStorage {
  const FlutterSecureSessionStorage({
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) : _storage = storage;

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
