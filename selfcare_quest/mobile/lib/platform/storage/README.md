# Platform Secure Storage Boundary

Authentication tokens (short-lived access token and revocable refresh token)
are stored behind `SecureSessionStorage`, keeping OS keystore code separate from
feature UI and business logic.

`FlutterSecureSessionStorage` adapts `flutter_secure_storage` to the
`SecureSessionStorage` contract. The plugin uses Android Keystore-protected
storage and the iOS Keychain; no custom method channel is required. Keep tokens
out of logs and ordinary preferences.

The native Flutter project wrappers are generated separately with
`flutter create --platforms android,ios .` from the `mobile` directory.
