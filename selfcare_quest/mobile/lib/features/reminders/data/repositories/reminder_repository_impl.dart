import '../../domain/entities/selfcare_reminder.dart';
import '../../domain/repositories/reminder_repository.dart';

class ReminderRepositoryImpl implements ReminderRepository {
  const ReminderRepositoryImpl();

  @override
  Future<List<SelfcareReminder>> getReminders() {
    throw UnimplementedError('Connect reminder storage before loading reminders.');
  }
}
