import '../../../../core/data/api_client.dart';
import '../../domain/entities/quest.dart';
import '../../domain/repositories/quest_repository.dart';

class QuestRepositoryImpl implements QuestRepository {
  const QuestRepositoryImpl(this._client);

  final ApiClient _client;

  @override
  Future<List<Quest>> getQuests() async {
    final data = await _client.get('/quests', authenticated: false) as List<dynamic>;
    return data.map((item) {
      final json = item as Map<String, dynamic>;
      return Quest(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
      );
    }).toList(growable: false);
  }
}
