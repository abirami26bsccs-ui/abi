import '../../domain/entities/habit.dart';
import '../../domain/repositories/habit_repository.dart';

class HabitRepositoryImpl implements HabitRepository {
  const HabitRepositoryImpl();

  @override
  Future<List<Habit>> getHabits() {
    throw UnimplementedError('Connect habit storage before loading habits.');
  }
}
