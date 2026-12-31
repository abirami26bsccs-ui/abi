import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selfcare_quest/app/selfcare_quest_app.dart';
import 'package:selfcare_quest/core/application/selfcare_controller.dart';
import 'package:selfcare_quest/core/domain/journey_snapshot.dart';
import 'package:selfcare_quest/core/domain/selfcare_repository.dart';

void main() {
  testWidgets('navigates across all SelfCareQuest screens with live state', (
    tester,
  ) async {
    await tester.pumpWidget(
      SelfcareQuestApp(controller: SelfcareController(_MemoryRepository())),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining(RegExp(r'^Good (morning|afternoon|evening),$')),
      findsOneWidget,
    );
    expect(find.text('Your next steps'), findsOneWidget);
    expect(find.text('Activities'), findsOneWidget);
    expect(find.text('Progress'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    await tester.tap(find.text('Activities'));
    await tester.pumpAndSettle();
    expect(find.text('Activity reminders'), findsOneWidget);
    expect(find.text('Start with one small intention'), findsOneWidget);

    await tester.tap(find.text('New activity'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Drink some water');
    await tester.ensureVisible(find.text('Save reminder'));
    await tester.tap(find.text('Save reminder'));
    await tester.pumpAndSettle();
    expect(find.text('Drink some water'), findsOneWidget);

    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('Your progress'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsWidgets);

    await tester.tap(find.text('Rewards'));
    await tester.pumpAndSettle();
    expect(find.text('Your rewards'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Missed alerts'));
    await tester.pumpAndSettle();
    expect(find.text('A fresh start'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sound settings'));
    await tester.pumpAndSettle();
    expect(find.text('Sound effects'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Proof of care'));
    await tester.pumpAndSettle();
    expect(find.text('Capture a moment'), findsOneWidget);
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
