import '../entities/selfcare_reminder.dart';

abstract interface class ReminderRepository {
  Future<List<SelfcareReminder>> getReminders();

  Future<SelfcareReminder> createReminder({
    required String title,
    required DateTime scheduledAt,
  });

  Future<SelfcareReminder> updateReminder({
    required String id,
    String? title,
    DateTime? scheduledAt,
    bool? completed,
  });

  Future<void> deleteReminder(String id);
}
