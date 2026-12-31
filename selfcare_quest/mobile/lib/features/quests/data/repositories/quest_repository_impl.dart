import '../../domain/entities/quest.dart';
import '../../domain/repositories/quest_repository.dart';

class QuestRepositoryImpl implements QuestRepository {
  const QuestRepositoryImpl();

  @override
  Future<List<Quest>> getQuests() {
    throw UnimplementedError('Connect quest storage before loading quests.');
  }
}
