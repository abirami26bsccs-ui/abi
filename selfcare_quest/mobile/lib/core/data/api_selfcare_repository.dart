import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../../features/proofs/domain/entities/proof_entry.dart';
import '../../features/reminders/domain/entities/activity_reminder.dart';
import '../../features/rewards/domain/entities/reward.dart';
import '../domain/journey_snapshot.dart';
import '../domain/monthly_progress_report.dart';
import '../domain/progress_summary.dart';
import '../domain/selfcare_repository.dart';
import 'api_client.dart';

class ApiSelfcareRepository implements SelfcareRepository {
  ApiSelfcareRepository(this._client);

  final ApiClient _client;

  @override
  Future<JourneySnapshot> load() async {
    final results = await Future.wait<dynamic>([
      _client.get('/profile'),
      _client.get('/reminders'),
      _client.get('/proofs'),
      _client.get('/rewards'),
      _client.get('/progress'),
    ]);

    final profile = results[0] as Map<String, dynamic>;
    final rawReminders = results[1] as List<dynamic>;
    final rawProofs = results[2] as List<dynamic>;
    final rewards = results[3] as Map<String, dynamic>;
    final progress = ProgressSummary.fromJson(
      results[4] as Map<String, dynamic>,
    );

    final reminders = rawReminders
        .map((item) => _reminderFromJson(item as Map<String, dynamic>))
        .toList(growable: false);

    final proofs = <ProofEntry>[];
    for (final item in rawProofs) {
      final json = item as Map<String, dynamic>;
      final id = json['id'] as String;
      final mimeType = json['mimeType'] as String? ?? 'image/jpeg';
      final imageUrl = json['imageUrl'] as String;
      final localPath = await _cacheImage(
        folder: 'proof_cache',
        fileStem: id,
        mimeType: mimeType,
        imageUrl: imageUrl,
      );
      proofs.add(
        ProofEntry(
          id: id,
          title: json['title'] as String,
          filePath: localPath,
          createdAt: DateTime.parse(json['createdAt'] as String),
        ),
      );
    }

    String? avatarPath;
    final avatarUrl = profile['avatarUrl'] as String?;
    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      try {
        final avatarBytes = await _client.getBytes(avatarUrl);
        avatarPath = await _writeCachedFile(
          folder: 'avatar_cache',
          fileStem: 'profile_avatar',
          extension: 'jpg',
          bytes: avatarBytes,
        );
      } catch (_) {
        avatarPath = null;
      }
    }

    final rewardItems = (rewards['items'] as List<dynamic>? ?? const [])
        .map((item) => Reward.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    final claimedRewardIds = rewardItems
        .where((reward) => reward.claimed)
        .map((reward) => reward.id)
        .toSet();

    return JourneySnapshot(
      reminders: reminders,
      proofs: proofs,
      displayName: profile['displayName'] as String? ?? 'SelfCare Explorer',
      email: profile['email'] as String? ?? '',
      avatarPath: avatarPath,
      timezone: profile['timezone'] as String? ?? 'UTC',
      wakeTime: profile['wakeTime'] as String? ?? '07:00',
      sleepTime: profile['sleepTime'] as String? ?? '22:30',
      soundsEnabled: profile['soundsEnabled'] as bool? ?? true,
      notificationsEnabled: profile['notificationsEnabled'] as bool? ?? true,
      exactAlarmsEnabled: profile['exactAlarmsEnabled'] as bool? ?? false,
      claimedRewardIds: claimedRewardIds,
      progress: progress,
      rewards: rewardItems,
    );
  }

  @override
  Future<ProgressSummary> loadProgress() async {
    final data = await _client.get('/progress') as Map<String, dynamic>;
    return ProgressSummary.fromJson(data);
  }

  @override
  Future<MonthlyProgressReport> loadMonthlyProgress(DateTime month) async {
    final monthKey =
        '${month.year}-${month.month.toString().padLeft(2, '0')}';
    final data = await _client.get(
          '/progress/monthly',
          queryParameters: {'month': monthKey},
        )
        as Map<String, dynamic>;
    return MonthlyProgressReport.fromJson(data);
  }

  @override
  Future<ActivityReminder> createReminder({
    required String title,
    required DateTime dueAt,
    String recurrenceRule = 'once',
  }) async {
    final data = await _client.post(
      '/reminders',
      body: {
        'title': title.trim(),
        'dueAt': dueAt.toUtc().toIso8601String(),
        'recurrenceRule': recurrenceRule,
      },
    ) as Map<String, dynamic>;
    return _reminderFromJson(data);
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
    final data = await _client.patch(
      '/reminders/$id',
      body: {
        if (title != null) 'title': title.trim(),
        if (dueAt != null) 'dueAt': dueAt.toUtc().toIso8601String(),
        if (completed != null) 'completed': completed,
        if (status != null) 'status': status,
        if (method != null) 'method': method,
      },
    ) as Map<String, dynamic>;
    return _reminderFromJson(data);
  }

  @override
  Future<void> deleteReminder(String id) {
    return _client.delete('/reminders/$id');
  }

  @override
  Future<ProofEntry> uploadProof({
    required String title,
    required Uint8List bytes,
    required String extension,
  }) async {
    final safeExtension = extension.toLowerCase();
    final contentType = switch (safeExtension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => throw ArgumentError.value(
        extension,
        'extension',
        'Choose a JPEG, PNG, or WebP image.',
      ),
    };
    final data = await _client.postMultipart(
      '/proofs',
      fields: {'title': title.trim()},
      fileField: 'image',
      fileName: 'proof.$safeExtension',
      contentType: contentType,
      bytes: bytes,
    ) as Map<String, dynamic>;
    final id = data['id'] as String;
    final cachedPath = await _writeCachedFile(
      folder: 'proof_cache',
      fileStem: id,
      extension: safeExtension,
      bytes: bytes,
    );
    return ProofEntry(
      id: id,
      title: data['title'] as String,
      filePath: cachedPath,
      createdAt: DateTime.parse(data['createdAt'] as String),
    );
  }

  @override
  Future<void> deleteProof({
    required String id,
    required String filePath,
  }) async {
    await _client.delete('/proofs/$id');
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
    await _client.patch(
      '/profile',
      body: {
        'displayName': displayName.trim(),
        if (email.trim().isNotEmpty) 'email': email.trim(),
        if (timezone != null) 'timezone': timezone.trim(),
        if (wakeTime != null) 'wakeTime': wakeTime,
        if (sleepTime != null) 'sleepTime': sleepTime,
        if (notificationsEnabled != null)
          'notificationsEnabled': notificationsEnabled,
        if (exactAlarmsEnabled != null)
          'exactAlarmsEnabled': exactAlarmsEnabled,
      },
    );
  }

  @override
  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String extension,
  }) async {
    final safeExtension = extension.toLowerCase();
    await _client.put(
      '/profile/avatar',
      body: {
        'extension': safeExtension,
        'contentBase64': base64Encode(bytes),
      },
    );
    return _writeCachedFile(
      folder: 'avatar_cache',
      fileStem: 'profile_avatar',
      extension: safeExtension,
      bytes: bytes,
    );
  }

  @override
  Future<void> deleteAvatar(String? currentAvatarPath) async {
    await _client.delete('/profile/avatar');
    if (currentAvatarPath != null) {
      final file = File(currentAvatarPath);
      if (await file.exists()) await file.delete();
    }
  }

  @override
  Future<void> setSoundsEnabled(bool enabled) async {
    await _client.patch('/profile', body: {'soundsEnabled': enabled});
  }

  @override
  Future<void> claimReward(String rewardId) async {
    await _client.post('/rewards/$rewardId/claim');
  }

  ActivityReminder _reminderFromJson(Map<String, dynamic> json) {
    return ActivityReminder(
      id: json['id'] as String,
      title: json['title'] as String,
      dueAt: DateTime.parse(json['dueAt'] as String),
      completedAt: json['completedAt'] == null
          ? null
          : DateTime.parse(json['completedAt'] as String),
      status: json['status'] as String?,
      completionMethod: json['completionMethod'] as String?,
      recurrenceRule: json['recurrenceRule'] as String? ?? 'once',
      timezone: json['timezone'] as String? ?? 'UTC',
    );
  }

  Future<String> _cacheImage({
    required String folder,
    required String fileStem,
    required String mimeType,
    required String imageUrl,
  }) async {
    final extension = switch (mimeType) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => 'jpg',
    };
    final bytes = await _client.getBytes(imageUrl);
    return _writeCachedFile(
      folder: folder,
      fileStem: fileStem,
      extension: extension,
      bytes: bytes,
    );
  }

  Future<String> _writeCachedFile({
    required String folder,
    required String fileStem,
    required String extension,
    required Uint8List bytes,
  }) async {
    final supportDir = await getApplicationSupportDirectory();
    final cacheDir = Directory(
      path.join(supportDir.path, 'selfcare_quest', folder),
    );
    await cacheDir.create(recursive: true);
    final filePath = path.join(cacheDir.path, '$fileStem.$extension');
    await File(filePath).writeAsBytes(bytes, flush: true);
    return filePath;
  }
}
