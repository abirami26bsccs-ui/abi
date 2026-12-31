import '../entities/habit.dart';

abstract interface class HabitRepository {
  Future<List<Habit>> getHabits();
}
