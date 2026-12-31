import '../entities/quest.dart';

abstract interface class QuestRepository {
  Future<List<Quest>> getQuests();
}
