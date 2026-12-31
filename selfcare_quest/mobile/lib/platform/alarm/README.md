# Device-Specific Alarm Boundary

All OS-level alarm scheduling lives behind `AlarmScheduler` (defined in
`../../features/reminders/domain/alarm_scheduler.dart`) and this platform
adapter directory. Feature UI, domain logic, the Node.js API, and PostgreSQL
schemas never call platform alarm APIs directly.

## Method channel contract

- **Channel**: `selfcare_quest/alarms`
- **`schedule`**: `{ id: String, title: String, scheduledAt: String (ISO-8601 UTC) }`
- **`cancel`**: `{ id: String }`

## Native implementation checklist

When generating native wrappers (`flutter create --platforms android,ios .`):

- **Android**: Register a handler in `MainActivity` backed by `AlarmManager`
  and a `BroadcastReceiver`, plus notification channel setup and exact-alarm /
  notification permissions in `AndroidManifest.xml`.
- **iOS**: Register a handler in `AppDelegate` backed by
  `UNUserNotificationCenter` and request notification authorization before
  scheduling alarms.
