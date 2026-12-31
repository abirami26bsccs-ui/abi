import '../entities/habit.dart';

abstract interface class HabitRepository {
  Future<List<Habit>> getHabits();

  Future<Habit> createHabit(String title);

  Future<Habit> setHabitCompleted(String id, bool isCompletedToday);

  Future<void> deleteHabit(String id);
}
