# Platform Secure Storage Boundary

Authentication tokens (short-lived access token and revocable refresh token)
are stored behind `SecureSessionStorage`, keeping OS keystore code separate from
feature UI and business logic.

## Method channel contract

- **Channel**: `selfcare_quest/secure_storage`
- **`read`**: `{ key: String }` -> `String?`
- **`write`**: `{ key: String, value: String }` -> `void`
- **`delete`**: `{ key: String }` -> `void`

## Native implementation checklist

When generating native wrappers (`flutter create --platforms android,ios .`):

- **Android**: Implement the channel in `MainActivity` using
  `EncryptedSharedPreferences` backed by the Android Keystore (`MasterKey`).
- **iOS**: Implement the channel in `AppDelegate` using Keychain Services
  (`SecItemAdd` / `SecItemCopyMatching` / `SecItemDelete` with
  `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`).
