import 'dart:typed_data';

import '../../features/proofs/domain/entities/proof_entry.dart';
import '../../features/reminders/domain/entities/activity_reminder.dart';
import 'journey_snapshot.dart';
import 'monthly_progress_report.dart';
import 'progress_summary.dart';

abstract interface class SelfcareRepository {
  Future<JourneySnapshot> load();

  Future<ProgressSummary> loadProgress();

  Future<MonthlyProgressReport> loadMonthlyProgress(DateTime month);

  Future<ActivityReminder> createReminder({
    required String title,
    required DateTime dueAt,
    String recurrenceRule = 'once',
  });

  Future<ActivityReminder> updateReminder({
    required String id,
    String? title,
    DateTime? dueAt,
    bool? completed,
    String? status,
    String? method,
  });

  Future<void> deleteReminder(String id);

  Future<ProofEntry> uploadProof({
    required String title,
    required Uint8List bytes,
    required String extension,
  });

  Future<void> deleteProof({
    required String id,
    required String filePath,
  });

  Future<void> updateProfile({
    required String displayName,
    required String email,
    String? timezone,
    String? wakeTime,
    String? sleepTime,
    bool? notificationsEnabled,
    bool? exactAlarmsEnabled,
  });

  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String extension,
  });

  Future<void> deleteAvatar(String? currentAvatarPath);

  Future<void> setSoundsEnabled(bool enabled);

  Future<void> claimReward(String rewardId);
}
