import '../../features/proofs/domain/entities/proof_entry.dart';
import '../../features/reminders/domain/entities/activity_reminder.dart';

class JourneySnapshot {
  const JourneySnapshot({
    this.reminders = const [],
    this.proofs = const [],
    this.displayName = 'Selfcare Explorer',
    this.email = '',
    this.soundsEnabled = true,
    this.claimedRewardIds = const {},
  });

  final List<ActivityReminder> reminders;
  final List<ProofEntry> proofs;
  final String displayName;
  final String email;
  final bool soundsEnabled;
  final Set<String> claimedRewardIds;

  JourneySnapshot copyWith({
    List<ActivityReminder>? reminders,
    List<ProofEntry>? proofs,
    String? displayName,
    String? email,
    bool? soundsEnabled,
    Set<String>? claimedRewardIds,
  }) {
    return JourneySnapshot(
      reminders: List.unmodifiable(reminders ?? this.reminders),
      proofs: List.unmodifiable(proofs ?? this.proofs),
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      soundsEnabled: soundsEnabled ?? this.soundsEnabled,
      claimedRewardIds: Set.unmodifiable(
        claimedRewardIds ?? this.claimedRewardIds,
      ),
    );
  }

  Map<String, Object?> toJson() => {
    'reminders': reminders.map((reminder) => reminder.toJson()).toList(),
    'proofs': proofs.map((proof) => proof.toJson()).toList(),
    'displayName': displayName,
    'email': email,
    'soundsEnabled': soundsEnabled,
    'claimedRewardIds': claimedRewardIds.toList(),
  };

  factory JourneySnapshot.fromJson(Map<String, dynamic> json) {
    return JourneySnapshot(
      reminders: (json['reminders'] as List<dynamic>? ?? const [])
          .map(
            (value) => ActivityReminder.fromJson(
              value as Map<String, dynamic>,
            ),
          )
          .toList(growable: false),
      proofs: (json['proofs'] as List<dynamic>? ?? const [])
          .map((value) => ProofEntry.fromJson(value as Map<String, dynamic>))
          .toList(growable: false),
      displayName: json['displayName'] as String? ?? 'Selfcare Explorer',
      email: json['email'] as String? ?? '',
      soundsEnabled: json['soundsEnabled'] as bool? ?? true,
      claimedRewardIds: Set.unmodifiable(
        (json['claimedRewardIds'] as List<dynamic>? ?? const []).cast<String>(),
      ),
    );
  }
}
