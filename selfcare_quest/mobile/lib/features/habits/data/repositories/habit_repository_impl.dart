import '../../../../core/data/api_client.dart';
import '../../domain/entities/habit.dart';
import '../../domain/repositories/habit_repository.dart';

class HabitRepositoryImpl implements HabitRepository {
  const HabitRepositoryImpl(this._client);

  final ApiClient _client;

  Habit _fromJson(Map<String, dynamic> json) {
    return Habit(
      id: json['id'] as String,
      title: json['title'] as String,
      isCompletedToday: json['isCompletedToday'] as bool? ?? false,
    );
  }

  @override
  Future<List<Habit>> getHabits() async {
    final data = await _client.get('/habits') as List<dynamic>;
    return data
        .map((item) => _fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<Habit> createHabit(String title) async {
    final data = await _client.post(
      '/habits',
      body: {'title': title.trim()},
    ) as Map<String, dynamic>;
    return _fromJson(data);
  }

  @override
  Future<Habit> setHabitCompleted(String id, bool isCompletedToday) async {
    final data = await _client.patch(
      '/habits/$id',
      body: {'isCompletedToday': isCompletedToday},
    ) as Map<String, dynamic>;
    return _fromJson(data);
  }

  @override
  Future<void> deleteHabit(String id) {
    return _client.delete('/habits/$id');
  }
}
