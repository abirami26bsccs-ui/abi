import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../features/proofs/domain/entities/proof_entry.dart';
import '../../features/reminders/domain/entities/activity_reminder.dart';
import '../../features/rewards/domain/entities/reward.dart';
import '../domain/journey_snapshot.dart';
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

  int get completedCount =>
      _snapshot.reminders.where((reminder) => reminder.isComplete).length;

  int get points => completedCount * 10;

  List<ActivityReminder> missedAt(DateTime time) => List.unmodifiable(
    reminders.where((reminder) => reminder.isMissedAt(time)),
  );

  Future<void> initialize() async {
    _snapshot = await _repository.load();
    _isInitialized = true;
    notifyListeners();
  }

  Future<void> addReminder(String title, DateTime dueAt) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError.value(title, 'title', 'A reminder title is required.');
    }

    final reminder = ActivityReminder(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: cleanTitle,
      dueAt: dueAt,
    );
    await _commit(
      _snapshot.copyWith(reminders: [..._snapshot.reminders, reminder]),
    );
  }

  Future<void> setReminderComplete(String id, bool complete) async {
    var found = false;
    final reminders = _snapshot.reminders.map((reminder) {
      if (reminder.id != id) return reminder;
      found = true;
      return reminder.withCompletion(complete ? DateTime.now() : null);
    }).toList(growable: false);

    if (!found) throw StateError('Reminder "$id" no longer exists.');
    await _commit(_snapshot.copyWith(reminders: reminders));
  }

  Future<void> rescheduleReminder(String id, DateTime dueAt) async {
    var found = false;
    final reminders = _snapshot.reminders.map((reminder) {
      if (reminder.id != id) return reminder;
      found = true;
      return reminder.withDueAt(dueAt);
    }).toList(growable: false);

    if (!found) throw StateError('Reminder "$id" no longer exists.');
    await _commit(_snapshot.copyWith(reminders: reminders));
  }

  Future<void> removeReminder(String id) async {
    final reminders = _snapshot.reminders
        .where((reminder) => reminder.id != id)
        .toList(growable: false);
    if (reminders.length == _snapshot.reminders.length) {
      throw StateError('Reminder "$id" no longer exists.');
    }
    await _commit(_snapshot.copyWith(reminders: reminders));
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

    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final filePath = await _repository.storeProof(
      id: id,
      bytes: bytes,
      extension: extension,
    );
    final proof = ProofEntry(
      id: id,
      title: cleanTitle,
      filePath: filePath,
      createdAt: DateTime.now(),
    );
    try {
      await _commit(_snapshot.copyWith(proofs: [..._snapshot.proofs, proof]));
    } catch (error, stackTrace) {
      try {
        await _repository.deleteProofFile(filePath);
      } catch (cleanupError) {
        Error.throwWithStackTrace(
          StateError(
            'Could not save proof ($error) or remove its temporary file '
            '($cleanupError).',
          ),
          stackTrace,
        );
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<void> removeProof(String id) async {
    final proofIndex = _snapshot.proofs.indexWhere((value) => value.id == id);
    if (proofIndex < 0) throw StateError('Proof "$id" no longer exists.');
    final proof = _snapshot.proofs[proofIndex];
    await _commit(
      _snapshot.copyWith(
        proofs: _snapshot.proofs.where((value) => value.id != id).toList(),
      ),
    );
    await _repository.deleteProofFile(proof.filePath);
  }

  Future<void> updateProfile({
    required String displayName,
    required String email,
  }) async {
    final cleanName = displayName.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError.value(
        displayName,
        'displayName',
        'A name is required.',
      );
    }
    await _commit(
      _snapshot.copyWith(displayName: cleanName, email: email.trim()),
    );
  }

  Future<void> setSoundsEnabled(bool enabled) async {
    await _commit(_snapshot.copyWith(soundsEnabled: enabled));
  }

  Future<void> claimReward(Reward reward) async {
    final isCatalogReward = RewardCatalog.items.any(
      (item) =>
          item.id == reward.id &&
          item.pointsRequired == reward.pointsRequired,
    );
    if (!isCatalogReward) throw ArgumentError.value(reward, 'reward');
    if (points < reward.pointsRequired) {
      throw StateError('This reward has not been unlocked yet.');
    }
    if (_snapshot.claimedRewardIds.contains(reward.id)) {
      throw StateError('This reward has already been claimed.');
    }
    await _commit(
      _snapshot.copyWith(
        claimedRewardIds: {..._snapshot.claimedRewardIds, reward.id},
      ),
    );
  }

  Future<void> _commit(JourneySnapshot next) async {
    await _repository.save(next);
    _snapshot = next;
    notifyListeners();
  }
}
