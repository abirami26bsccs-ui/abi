import '../entities/selfcare_reminder.dart';

abstract interface class ReminderRepository {
  Future<List<SelfcareReminder>> getReminders();
}
