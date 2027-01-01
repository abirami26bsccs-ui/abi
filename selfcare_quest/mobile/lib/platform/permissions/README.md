# Just-In-Time Permissions Boundary

Runtime permissions are requested **only when the user activates the feature
that requires them** (never at app startup), isolated behind
`PermissionService`.

`PlatformPermissionService` uses the `permission_handler` plugin. Calls remain
just-in-time: camera permission is requested when taking a photo, and
notification/exact-alarm permissions when the user enables reminders. Gallery
selection uses the OS picker and grants access only to the image the user
selects, so the app does not request broad photo-library/storage access.

- **Android**:
  - Declare `CAMERA`, `POST_NOTIFICATIONS`, and
    `SCHEDULE_EXACT_ALARM` in the generated app manifest as appropriate.
  - The image picker uses the system photo picker; do not request broad storage
    access solely to select one image.
- **iOS**:
  - Add `NSCameraUsageDescription` and `NSPhotoLibraryUsageDescription` to
    `Runner/Info.plist` with user-facing explanations, and enable the camera,
    photos, and notifications permission-handler macros in `ios/Podfile` when
    using those permission APIs.
  - iOS has no Android-style exact-alarm toggle.

When a permission is denied, the UI explains the impact and offers the system
app-settings page when the permission can no longer be requested in-app.
