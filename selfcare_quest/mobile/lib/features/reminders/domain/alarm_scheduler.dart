import 'entities/selfcare_reminder.dart';

abstract interface class AlarmScheduler {
  Future<void> schedule(SelfcareReminder reminder);

  Future<void> cancel(String reminderId);
}
