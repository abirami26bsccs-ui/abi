/// Shared contract between the Dart alarm adapter and native OS handlers.
///
/// Keep all Android (`AlarmManager`) and iOS (`UNUserNotificationCenter`)
/// implementations behind this method channel so feature modules, domain logic,
/// backend API code, and database schemas stay platform-independent.
abstract final class AlarmChannelContract {
  static const channelName = 'selfcare_quest/alarms';

  static const scheduleMethod = 'schedule';
  static const cancelMethod = 'cancel';

  static const idArg = 'id';
  static const titleArg = 'title';
  static const scheduledAtArg = 'scheduledAt';
}
