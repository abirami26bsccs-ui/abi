import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/proofs/domain/entities/proof_entry.dart';
import '../../features/reminders/domain/entities/activity_reminder.dart';
import '../domain/journey_snapshot.dart';
import '../domain/monthly_progress_report.dart';
import '../domain/progress_summary.dart';
import '../domain/selfcare_repository.dart';

/// Device-local fallback implementation of [SelfcareRepository].
class LocalSelfcareRepository implements SelfcareRepository {
  static const _storageKey = 'selfcare_quest.journey.v1';
  static const _supportedExtensions = {'jpg', 'jpeg', 'png', 'webp'};

  @override
  Future<JourneySnapshot> load() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getString(_storageKey);
    if (stored == null) return const JourneySnapshot();

    final decoded = jsonDecode(stored);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Saved journey data is not a JSON object.');
    }
    return JourneySnapshot.fromJson(decoded);
  }

  @override
  Future<ProgressSummary> loadProgress() async => (await load()).progress;

  @override
  Future<MonthlyProgressReport> loadMonthlyProgress(DateTime month) {
    throw UnsupportedError(
      'Monthly reports require a server-synced completion history.',
    );
  }

  Future<void> _save(JourneySnapshot snapshot) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _storageKey,
      jsonEncode(snapshot.toJson()),
    );
    if (!saved) {
      throw StateError('The device did not persist the latest journey data.');
    }
  }

  @override
  Future<ActivityReminder> createReminder({
    required String title,
    required DateTime dueAt,
    String recurrenceRule = 'once',
  }) async {
    final snapshot = await load();
    final reminder = ActivityReminder(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title.trim(),
      dueAt: dueAt,
      recurrenceRule: recurrenceRule,
    );
    await _save(snapshot.copyWith(reminders: [...snapshot.reminders, reminder]));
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
    final snapshot = await load();
    ActivityReminder? updated;
    final nextReminders = snapshot.reminders.map((reminder) {
      if (reminder.id != id) return reminder;
      final next = ActivityReminder(
        id: reminder.id,
        title: title?.trim() ?? reminder.title,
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
        recurrenceRule: reminder.recurrenceRule,
        timezone: reminder.timezone,
      );
      updated = next;
      return next;
    }).toList(growable: false);

    if (updated == null) throw StateError('Reminder "$id" no longer exists.');
    await _save(snapshot.copyWith(reminders: nextReminders));
    return updated!;
  }

  @override
  Future<void> deleteReminder(String id) async {
    final snapshot = await load();
    final nextReminders = snapshot.reminders
        .where((reminder) => reminder.id != id)
        .toList(growable: false);
    if (nextReminders.length == snapshot.reminders.length) {
      throw StateError('Reminder "$id" no longer exists.');
    }
    await _save(snapshot.copyWith(reminders: nextReminders));
  }

  @override
  Future<ProofEntry> uploadProof({
    required String title,
    required Uint8List bytes,
    required String extension,
  }) async {
    final safeExtension = extension.toLowerCase();
    if (!_supportedExtensions.contains(safeExtension)) {
      throw ArgumentError.value(
        extension,
        'extension',
        'Choose a JPEG, PNG, or WebP image.',
      );
    }
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final filePath = await _writeImageFile(
      folder: 'proofs',
      fileStem: id,
      extension: safeExtension,
      bytes: bytes,
    );

    final proof = ProofEntry(
      id: id,
      title: title.trim(),
      filePath: filePath,
      createdAt: DateTime.now(),
    );
    final snapshot = await load();
    await _save(snapshot.copyWith(proofs: [...snapshot.proofs, proof]));
    return proof;
  }

  @override
  Future<void> deleteProof({
    required String id,
    required String filePath,
  }) async {
    final snapshot = await load();
    await _save(
      snapshot.copyWith(
        proofs: snapshot.proofs.where((value) => value.id != id).toList(),
      ),
    );
    final file = File(filePath);
    if (await file.exists()) await file.delete();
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
    final snapshot = await load();
    await _save(
      snapshot.copyWith(
        displayName: displayName.trim(),
        email: email.trim(),
        timezone: timezone ?? snapshot.timezone,
        wakeTime: wakeTime ?? snapshot.wakeTime,
        sleepTime: sleepTime ?? snapshot.sleepTime,
        notificationsEnabled:
            notificationsEnabled ?? snapshot.notificationsEnabled,
        exactAlarmsEnabled: exactAlarmsEnabled ?? snapshot.exactAlarmsEnabled,
      ),
    );
  }

  @override
  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String extension,
  }) async {
    final safeExtension = extension.toLowerCase();
    if (!_supportedExtensions.contains(safeExtension)) {
      throw ArgumentError.value(
        extension,
        'extension',
        'Choose a JPEG, PNG, or WebP image.',
      );
    }
    final filePath = await _writeImageFile(
      folder: 'avatars',
      fileStem: 'profile_avatar',
      extension: safeExtension,
      bytes: bytes,
    );
    final snapshot = await load();
    await _save(snapshot.copyWith(avatarPath: filePath));
    return filePath;
  }

  @override
  Future<void> deleteAvatar(String? currentAvatarPath) async {
    final snapshot = await load();
    await _save(snapshot.copyWith(clearAvatar: true));
    if (currentAvatarPath != null) {
      final file = File(currentAvatarPath);
      if (await file.exists()) await file.delete();
    }
  }

  @override
  Future<void> setSoundsEnabled(bool enabled) async {
    final snapshot = await load();
    await _save(snapshot.copyWith(soundsEnabled: enabled));
  }

  @override
  Future<void> claimReward(String rewardId) async {
    final snapshot = await load();
    await _save(
      snapshot.copyWith(
        claimedRewardIds: {...snapshot.claimedRewardIds, rewardId},
        rewards: snapshot.rewards
            .map(
              (reward) =>
                  reward.id == rewardId ? reward.copyWith(claimed: true) : reward,
            )
            .toList(growable: false),
      ),
    );
  }

  Future<String> _writeImageFile({
    required String folder,
    required String fileStem,
    required String extension,
    required Uint8List bytes,
  }) async {
    final supportDirectory = await getApplicationSupportDirectory();
    final targetDirectory = Directory(
      path.join(supportDirectory.path, 'selfcare_quest', folder),
    );
    await targetDirectory.create(recursive: true);

    final filePath = path.join(targetDirectory.path, '$fileStem.$extension');
    await File(filePath).writeAsBytes(bytes, flush: true);
    return filePath;
  }
}
