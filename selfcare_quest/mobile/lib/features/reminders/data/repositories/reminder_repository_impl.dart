import '../../../../core/data/api_client.dart';
import '../../domain/entities/selfcare_reminder.dart';
import '../../domain/repositories/reminder_repository.dart';

class ReminderRepositoryImpl implements ReminderRepository {
  const ReminderRepositoryImpl(this._client);

  final ApiClient _client;

  SelfcareReminder _fromJson(Map<String, dynamic> json) {
    return SelfcareReminder(
      id: json['id'] as String,
      title: json['title'] as String,
      scheduledAt: DateTime.parse(json['dueAt'] as String),
    );
  }

  @override
  Future<List<SelfcareReminder>> getReminders() async {
    final data = await _client.get('/reminders') as List<dynamic>;
    return data
        .map((item) => _fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<SelfcareReminder> createReminder({
    required String title,
    required DateTime scheduledAt,
  }) async {
    final data = await _client.post(
      '/reminders',
      body: {
        'title': title.trim(),
        'dueAt': scheduledAt.toUtc().toIso8601String(),
      },
    ) as Map<String, dynamic>;
    return _fromJson(data);
  }

  @override
  Future<SelfcareReminder> updateReminder({
    required String id,
    String? title,
    DateTime? scheduledAt,
    bool? completed,
  }) async {
    final body = <String, Object?>{
      if (title != null) 'title': title.trim(),
      if (scheduledAt != null) 'dueAt': scheduledAt.toUtc().toIso8601String(),
      if (completed != null) 'completed': completed,
    };
    final data = await _client.patch(
      '/reminders/$id',
      body: body,
    ) as Map<String, dynamic>;
    return _fromJson(data);
  }

  @override
  Future<void> deleteReminder(String id) {
    return _client.delete('/reminders/$id');
  }
}
