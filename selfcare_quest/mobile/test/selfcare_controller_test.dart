import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:selfcare_quest/core/application/selfcare_controller.dart';
import 'package:selfcare_quest/core/domain/journey_snapshot.dart';
import 'package:selfcare_quest/core/domain/selfcare_repository.dart';

void main() {
  test('activity completion updates missed state, points, and persistence', () async {
    final repository = _MemoryRepository();
    final controller = SelfcareController(repository);
    await controller.initialize();

    final dueAt = DateTime.now().subtract(const Duration(minutes: 5));
    await controller.addReminder('Take a mindful pause', dueAt);
    final reminder = controller.reminders.single;

    expect(controller.missedAt(DateTime.now()), hasLength(1));
    expect(controller.points, 0);

    await controller.setReminderComplete(reminder.id, true);

    expect(controller.missedAt(DateTime.now()), isEmpty);
    expect(controller.points, 10);
    expect(repository.snapshot.reminders.single.isComplete, isTrue);
  });
}

class _MemoryRepository implements SelfcareRepository {
  JourneySnapshot snapshot = const JourneySnapshot();

  @override
  Future<JourneySnapshot> load() async => snapshot;

  @override
  Future<void> save(JourneySnapshot value) async {
    snapshot = value;
  }

  @override
  Future<String> storeProof({
    required String id,
    required Uint8List bytes,
    required String extension,
  }) async => '$id.$extension';

  @override
  Future<void> deleteProofFile(String filePath) async {}
}
