import 'package:flutter/services.dart';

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

class MethodChannelSecureSessionStorage implements SecureSessionStorage {
  const MethodChannelSecureSessionStorage();

  static const channelName = 'selfcare_quest/secure_storage';
  static const _channel = MethodChannel(channelName);

  @override
  Future<String?> read(String key) {
    return _channel.invokeMethod<String>('read', {'key': key});
  }

  @override
  Future<void> write({required String key, required String value}) {
    return _channel.invokeMethod<void>('write', {'key': key, 'value': value});
  }

  @override
  Future<void> delete(String key) {
    return _channel.invokeMethod<void>('delete', {'key': key});
  }
}
