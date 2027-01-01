import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selfcare_quest/app/selfcare_quest_app.dart';
import 'package:selfcare_quest/core/application/selfcare_controller.dart';
import 'package:selfcare_quest/core/domain/journey_snapshot.dart';
import 'package:selfcare_quest/core/domain/monthly_progress_report.dart';
import 'package:selfcare_quest/core/domain/progress_summary.dart';
import 'package:selfcare_quest/core/domain/selfcare_repository.dart';
import 'package:selfcare_quest/features/proofs/domain/entities/proof_entry.dart';
import 'package:selfcare_quest/features/reminders/domain/entities/activity_reminder.dart';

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
    expect(find.text('Monthly report'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsWidgets);

    await tester.ensureVisible(find.text('Rewards'));
    await tester.tap(find.text('Rewards'));
    await tester.pumpAndSettle();
    expect(find.text('Your rewards'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Missed alerts'));
    await tester.tap(find.text('Missed alerts'));
    await tester.pumpAndSettle();
    expect(find.text('A fresh start'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Sound settings'));
    await tester.tap(find.text('Sound settings'));
    await tester.pumpAndSettle();
    expect(find.text('Sound effects'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Proof of care'));
    await tester.tap(find.text('Proof of care'));
    await tester.pumpAndSettle();
    expect(find.text('Capture a moment'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Profile setup'));
    await tester.tap(find.text('Profile setup'));
    await tester.pumpAndSettle();
    expect(find.text('Set up your profile'), findsOneWidget);
  });
}

class _MemoryRepository implements SelfcareRepository {
  JourneySnapshot snapshot = const JourneySnapshot();
  int _nextId = 1;

  @override
  Future<JourneySnapshot> load() async => snapshot;

  @override
  Future<ProgressSummary> loadProgress() async => snapshot.progress;

  @override
  Future<MonthlyProgressReport> loadMonthlyProgress(DateTime month) async {
    return MonthlyProgressReport(
      month: '${month.year}-${month.month.toString().padLeft(2, '0')}',
      timezone: 'UTC',
      summary: const MonthlyProgressTotals(
        completedCount: 0,
        missedCount: 0,
        skippedCount: 0,
        pendingCount: 0,
        lateCount: 0,
        points: 0,
        xpEarned: 0,
        xpReversed: 0,
      ),
      days: const [],
    );
  }

  @override
  Future<ActivityReminder> createReminder({
    required String title,
    required DateTime dueAt,
  }) async {
    final reminder = ActivityReminder(
      id: '${_nextId++}',
      title: title,
      dueAt: dueAt,
    );
    snapshot = snapshot.copyWith(reminders: [...snapshot.reminders, reminder]);
    return reminder;
  }

  @override
  Future<ActivityReminder> updateReminder({
    required String id,
    String? title,
    DateTime? dueAt,
    bool? completed,
    String? status,
    String? method,
  }) async {
    late ActivityReminder updated;
    final next = snapshot.reminders.map((reminder) {
      if (reminder.id != id) return reminder;
      updated = ActivityReminder(
        id: reminder.id,
        title: title ?? reminder.title,
        dueAt: dueAt ?? reminder.dueAt,
        completedAt: completed == null
            ? reminder.completedAt
            : completed
                ? DateTime.now()
                : null,
        status: status ??
            (completed == null
                ? reminder.status
                : completed
                    ? 'completed'
                    : 'pending'),
        completionMethod: method ?? reminder.completionMethod,
      );
      return updated;
    }).toList(growable: false);
    snapshot = snapshot.copyWith(reminders: next);
    return updated;
  }

  @override
  Future<void> deleteReminder(String id) async {
    snapshot = snapshot.copyWith(
      reminders: snapshot.reminders.where((r) => r.id != id).toList(),
    );
  }

  @override
  Future<ProofEntry> uploadProof({
    required String title,
    required Uint8List bytes,
    required String extension,
  }) async {
    final proof = ProofEntry(
      id: '${_nextId++}',
      title: title,
      filePath: 'proof.$extension',
      createdAt: DateTime.now(),
    );
    snapshot = snapshot.copyWith(proofs: [...snapshot.proofs, proof]);
    return proof;
  }

  @override
  Future<void> deleteProof({
    required String id,
    required String filePath,
  }) async {
    snapshot = snapshot.copyWith(
      proofs: snapshot.proofs.where((p) => p.id != id).toList(),
    );
  }

  @override
  Future<void> updateProfile({
    required String displayName,
    required String email,
    String? timezone,
    String? wakeTime,
    String? sleepTime,
    bool? notificationsEnabled,
    bool? exactAlarmsEnabled,
  }) async {
    snapshot = snapshot.copyWith(
      displayName: displayName,
      email: email,
      timezone: timezone ?? snapshot.timezone,
      wakeTime: wakeTime ?? snapshot.wakeTime,
      sleepTime: sleepTime ?? snapshot.sleepTime,
      notificationsEnabled:
          notificationsEnabled ?? snapshot.notificationsEnabled,
      exactAlarmsEnabled: exactAlarmsEnabled ?? snapshot.exactAlarmsEnabled,
    );
  }

  @override
  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String extension,
  }) async {
    final avatarPath = 'avatar.$extension';
    snapshot = snapshot.copyWith(avatarPath: avatarPath);
    return avatarPath;
  }

  @override
  Future<void> deleteAvatar(String? currentAvatarPath) async {
    snapshot = snapshot.copyWith(clearAvatar: true);
  }

  @override
  Future<void> setSoundsEnabled(bool enabled) async {
    snapshot = snapshot.copyWith(soundsEnabled: enabled);
  }

  @override
  Future<void> claimReward(String rewardId) async {
    snapshot = snapshot.copyWith(
      claimedRewardIds: {...snapshot.claimedRewardIds, rewardId},
    );
  }
}
