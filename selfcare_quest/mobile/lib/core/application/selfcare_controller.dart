import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../features/proofs/domain/entities/proof_entry.dart';
import '../../features/reminders/domain/entities/activity_reminder.dart';
import '../../features/rewards/domain/entities/reward.dart';
import '../domain/journey_snapshot.dart';
import '../domain/monthly_progress_report.dart';
import '../domain/selfcare_repository.dart';

class SelfcareController extends ChangeNotifier {
  SelfcareController(this._repository);

  final SelfcareRepository _repository;
  JourneySnapshot _snapshot = const JourneySnapshot();
  bool _isInitialized = false;

  JourneySnapshot get snapshot => _snapshot;
  bool get isInitialized => _isInitialized;

  List<ActivityReminder> get reminders {
    final values = [..._snapshot.reminders];
    values.sort((first, second) => first.dueAt.compareTo(second.dueAt));
    return List.unmodifiable(values);
  }

  List<ProofEntry> get proofs {
    final values = [..._snapshot.proofs];
    values.sort((first, second) => second.createdAt.compareTo(first.createdAt));
    return List.unmodifiable(values);
  }

  int get completedCount => _snapshot.progress.completedCount;

  int get points => _snapshot.progress.points;

  Future<void> refreshProgress() async {
    final progress = await _repository.loadProgress();
    _update(_snapshot.copyWith(progress: progress));
  }

  Future<MonthlyProgressReport> loadMonthlyProgress(DateTime month) =>
      _repository.loadMonthlyProgress(month);

  List<ActivityReminder> missedAt(DateTime time) => List.unmodifiable(
    reminders.where((reminder) => reminder.isMissedAt(time)),
  );

  Future<void> initialize() async {
    _snapshot = await _repository.load();
    _isInitialized = true;
    notifyListeners();
  }

  void reset() {
    _snapshot = const JourneySnapshot();
    _isInitialized = false;
    notifyListeners();
  }

  Future<void> addReminder(
    String title,
    DateTime dueAt, {
    String recurrenceRule = 'once',
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError.value(title, 'title', 'A reminder title is required.');
    }

    final reminder = await _repository.createReminder(
      title: cleanTitle,
      dueAt: dueAt,
      recurrenceRule: recurrenceRule,
    );
    _update(_snapshot.copyWith(reminders: [..._snapshot.reminders, reminder]));
  }

  Future<void> setReminderComplete(String id, bool complete) async {
    final updated = await _repository.updateReminder(
      id: id,
      completed: complete,
      status: complete ? 'completed' : 'pending',
      method: complete ? 'tap' : null,
    );
    _replaceReminder(updated);
    await refreshProgress();
  }

  Future<void> skipReminder(String id) async {
    final updated = await _repository.updateReminder(
      id: id,
      status: 'skipped',
    );
    _replaceReminder(updated);
    await refreshProgress();
  }

  Future<void> rescheduleReminder(String id, DateTime dueAt) async {
    final updated = await _repository.updateReminder(id: id, dueAt: dueAt);
    _replaceReminder(updated);
  }

  Future<void> removeReminder(String id) async {
    await _repository.deleteReminder(id);
    _update(
      _snapshot.copyWith(
        reminders: _snapshot.reminders
            .where((reminder) => reminder.id != id)
            .toList(growable: false),
      ),
    );
    await refreshProgress();
  }

  Future<void> addProof({
    required String title,
    required Uint8List bytes,
    required String extension,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError.value(title, 'title', 'A proof title is required.');
    }
    if (bytes.isEmpty) {
      throw ArgumentError.value(bytes, 'bytes', 'The selected image is empty.');
    }

    final proof = await _repository.uploadProof(
      title: cleanTitle,
      bytes: bytes,
      extension: extension,
    );
    _update(_snapshot.copyWith(proofs: [..._snapshot.proofs, proof]));
    await refreshProgress();
  }

  Future<void> removeProof(String id) async {
    final proofIndex = _snapshot.proofs.indexWhere((value) => value.id == id);
    if (proofIndex < 0) throw StateError('Proof "$id" no longer exists.');
    final proof = _snapshot.proofs[proofIndex];
    await _repository.deleteProof(id: id, filePath: proof.filePath);
    _update(
      _snapshot.copyWith(
        proofs: _snapshot.proofs.where((value) => value.id != id).toList(),
      ),
    );
    await refreshProgress();
  }

  Future<void> updateProfile({
    required String displayName,
    required String email,
    String? timezone,
    String? wakeTime,
    String? sleepTime,
    bool? notificationsEnabled,
    bool? exactAlarmsEnabled,
  }) async {
    final cleanName = displayName.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError.value(
        displayName,
        'displayName',
        'A name is required.',
      );
    }
    final cleanEmail = email.trim();
    await _repository.updateProfile(
      displayName: cleanName,
      email: cleanEmail,
      timezone: timezone,
      wakeTime: wakeTime,
      sleepTime: sleepTime,
      notificationsEnabled: notificationsEnabled,
      exactAlarmsEnabled: exactAlarmsEnabled,
    );
    _update(
      _snapshot.copyWith(
        displayName: cleanName,
        email: cleanEmail.isEmpty ? _snapshot.email : cleanEmail,
        timezone: timezone ?? _snapshot.timezone,
        wakeTime: wakeTime ?? _snapshot.wakeTime,
        sleepTime: sleepTime ?? _snapshot.sleepTime,
        notificationsEnabled:
            notificationsEnabled ?? _snapshot.notificationsEnabled,
        exactAlarmsEnabled: exactAlarmsEnabled ?? _snapshot.exactAlarmsEnabled,
      ),
    );
  }

  Future<void> uploadAvatar({
    required Uint8List bytes,
    required String extension,
  }) async {
    if (bytes.isEmpty) {
      throw ArgumentError.value(bytes, 'bytes', 'The selected image is empty.');
    }
    final path = await _repository.uploadAvatar(
      bytes: bytes,
      extension: extension,
    );
    _update(_snapshot.copyWith(avatarPath: path));
  }

  Future<void> removeAvatar() async {
    await _repository.deleteAvatar(_snapshot.avatarPath);
    _update(_snapshot.copyWith(clearAvatar: true));
  }

  Future<void> setSoundsEnabled(bool enabled) async {
    await _repository.setSoundsEnabled(enabled);
    _update(_snapshot.copyWith(soundsEnabled: enabled));
  }

  Future<void> claimReward(Reward reward) async {
    Reward? currentReward;
    for (final item in _snapshot.rewards) {
      if (item.id == reward.id) {
        currentReward = item;
        break;
      }
    }
    if (currentReward == null) throw ArgumentError.value(reward, 'reward');
    if (currentReward.claimed ||
        _snapshot.claimedRewardIds.contains(reward.id)) {
      throw StateError('This reward has already been claimed.');
    }
    if (!currentReward.unlocked) {
      throw StateError('This reward has not been unlocked yet.');
    }
    await _repository.claimReward(reward.id);
    _update(
      _snapshot.copyWith(
        claimedRewardIds: {..._snapshot.claimedRewardIds, reward.id},
        rewards: _snapshot.rewards
            .map(
              (item) =>
                  item.id == reward.id ? item.copyWith(claimed: true) : item,
            )
            .toList(growable: false),
      ),
    );
  }

  void _replaceReminder(ActivityReminder updated) {
    final next = _snapshot.reminders
        .map((reminder) => reminder.id == updated.id ? updated : reminder)
        .toList(growable: false);
    _update(_snapshot.copyWith(reminders: next));
  }

  void _update(JourneySnapshot next) {
    _snapshot = next;
    notifyListeners();
  }
}
