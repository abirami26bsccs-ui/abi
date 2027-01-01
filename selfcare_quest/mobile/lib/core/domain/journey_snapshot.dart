import '../../features/proofs/domain/entities/proof_entry.dart';
import '../../features/reminders/domain/entities/activity_reminder.dart';
import '../../features/rewards/domain/entities/reward.dart';
import 'progress_summary.dart';

class JourneySnapshot {
  const JourneySnapshot({
    this.reminders = const [],
    this.proofs = const [],
    this.displayName = 'SelfCare Explorer',
    this.email = '',
    this.avatarPath,
    this.timezone = 'UTC',
    this.wakeTime = '07:00',
    this.sleepTime = '22:30',
    this.soundsEnabled = true,
    this.notificationsEnabled = true,
    this.exactAlarmsEnabled = false,
    this.claimedRewardIds = const {},
    this.progress = const ProgressSummary(),
    this.rewards = const [],
  });

  final List<ActivityReminder> reminders;
  final List<ProofEntry> proofs;
  final String displayName;
  final String email;
  final String? avatarPath;
  final String timezone;
  final String wakeTime;
  final String sleepTime;
  final bool soundsEnabled;
  final bool notificationsEnabled;
  final bool exactAlarmsEnabled;
  final Set<String> claimedRewardIds;
  final ProgressSummary progress;
  final List<Reward> rewards;

  JourneySnapshot copyWith({
    List<ActivityReminder>? reminders,
    List<ProofEntry>? proofs,
    String? displayName,
    String? email,
    String? avatarPath,
    bool clearAvatar = false,
    String? timezone,
    String? wakeTime,
    String? sleepTime,
    bool? soundsEnabled,
    bool? notificationsEnabled,
    bool? exactAlarmsEnabled,
    Set<String>? claimedRewardIds,
    ProgressSummary? progress,
    List<Reward>? rewards,
  }) {
    return JourneySnapshot(
      reminders: List.unmodifiable(reminders ?? this.reminders),
      proofs: List.unmodifiable(proofs ?? this.proofs),
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      avatarPath: clearAvatar ? null : (avatarPath ?? this.avatarPath),
      timezone: timezone ?? this.timezone,
      wakeTime: wakeTime ?? this.wakeTime,
      sleepTime: sleepTime ?? this.sleepTime,
      soundsEnabled: soundsEnabled ?? this.soundsEnabled,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      exactAlarmsEnabled: exactAlarmsEnabled ?? this.exactAlarmsEnabled,
      claimedRewardIds: Set.unmodifiable(
        claimedRewardIds ?? this.claimedRewardIds,
      ),
      progress: progress ?? this.progress,
      rewards: List.unmodifiable(rewards ?? this.rewards),
    );
  }

  Map<String, Object?> toJson() => {
    'reminders': reminders.map((reminder) => reminder.toJson()).toList(),
    'proofs': proofs.map((proof) => proof.toJson()).toList(),
    'displayName': displayName,
    'email': email,
    'avatarPath': avatarPath,
    'timezone': timezone,
    'wakeTime': wakeTime,
    'sleepTime': sleepTime,
    'soundsEnabled': soundsEnabled,
    'notificationsEnabled': notificationsEnabled,
    'exactAlarmsEnabled': exactAlarmsEnabled,
    'claimedRewardIds': claimedRewardIds.toList(),
    'progress': progress.toJson(),
    'rewards': rewards.map((reward) => reward.toJson()).toList(),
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
      displayName: json['displayName'] as String? ?? 'SelfCare Explorer',
      email: json['email'] as String? ?? '',
      avatarPath: json['avatarPath'] as String?,
      timezone: json['timezone'] as String? ?? 'UTC',
      wakeTime: json['wakeTime'] as String? ?? '07:00',
      sleepTime: json['sleepTime'] as String? ?? '22:30',
      soundsEnabled: json['soundsEnabled'] as bool? ?? true,
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      exactAlarmsEnabled: json['exactAlarmsEnabled'] as bool? ?? false,
      claimedRewardIds: Set.unmodifiable(
        (json['claimedRewardIds'] as List<dynamic>? ?? const []).cast<String>(),
      ),
      progress: json['progress'] == null
          ? const ProgressSummary()
          : ProgressSummary.fromJson(
              json['progress'] as Map<String, dynamic>,
            ),
      rewards: (json['rewards'] as List<dynamic>? ?? const [])
          .map((item) => Reward.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }
}
