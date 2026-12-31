# Just-In-Time Permissions Boundary

Runtime permissions are requested **only when the user activates the feature
that requires them** (never at app startup), isolated behind
`PermissionService`.

## Method channel contract

- **Channel**: `selfcare_quest/permissions`
- **`check`**: `{ permission: "camera" | "photos" | "notifications" | "exactAlarms" }` -> status string
- **`request`**: `{ permission: ... }` -> `"granted" | "denied" | "permanentlyDenied" | "restricted" | "unavailable"`
- **`openAppSettings`**: `{}` -> `bool`

## Native implementation checklist

- **Android**:
  - `camera` -> `Manifest.permission.CAMERA`
  - `photos` -> `READ_MEDIA_IMAGES` (API 33+) or `READ_EXTERNAL_STORAGE` (<=32) / Photo Picker
  - `notifications` -> `POST_NOTIFICATIONS` (API 33+)
  - `exactAlarms` -> `AlarmManager.canScheduleExactAlarms()` + `ACTION_REQUEST_SCHEDULE_EXACT_ALARM`
  - `openAppSettings` -> `Settings.ACTION_APPLICATION_DETAILS_SETTINGS`
- **iOS**:
  - `camera` -> `AVCaptureDevice` (`NSCameraUsageDescription`)
  - `photos` -> `PHPhotoLibrary` (`NSPhotoLibraryUsageDescription`)
  - `notifications` -> `UNUserNotificationCenter`
  - `exactAlarms` -> report `granted` when local notifications are authorized (iOS does not have Android's separate exact-alarm toggle)
  - `openAppSettings` -> `UIApplication.openSettingsURLString`
