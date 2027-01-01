class ProgressSummary {
  const ProgressSummary({
    this.completedCount = 0,
    this.missedCount = 0,
    this.skippedCount = 0,
    this.lateCount = 0,
    this.points = 0,
    this.streak = 0,
    this.proofCount = 0,
    this.weeklyCounts = const [],
  });

  final int completedCount;
  final int missedCount;
  final int skippedCount;
  final int lateCount;
  final int points;
  final int streak;
  final int proofCount;
  final List<DailyProgress> weeklyCounts;

  factory ProgressSummary.fromJson(Map<String, dynamic> json) {
    return ProgressSummary(
      completedCount: json['completedCount'] as int,
      missedCount: json['missedCount'] as int,
      skippedCount: json['skippedCount'] as int? ?? 0,
      lateCount: json['lateCount'] as int? ?? 0,
      points: json['points'] as int,
      streak: json['streak'] as int,
      proofCount: json['proofCount'] as int,
      weeklyCounts: (json['weeklyCounts'] as List<dynamic>)
          .map((item) => DailyProgress.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  Map<String, Object?> toJson() => {
    'completedCount': completedCount,
    'missedCount': missedCount,
    'skippedCount': skippedCount,
    'lateCount': lateCount,
    'points': points,
    'streak': streak,
    'proofCount': proofCount,
    'weeklyCounts': weeklyCounts.map((item) => item.toJson()).toList(),
  };
}

class DailyProgress {
  const DailyProgress({required this.date, required this.count});

  final DateTime date;
  final int count;

  factory DailyProgress.fromJson(Map<String, dynamic> json) {
    return DailyProgress(
      date: DateTime.parse(json['date'] as String),
      count: json['count'] as int,
    );
  }

  Map<String, Object?> toJson() => {
    'date': date.toIso8601String().substring(0, 10),
    'count': count,
  };
}
