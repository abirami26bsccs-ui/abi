class MonthlyProgressReport {
  const MonthlyProgressReport({
    required this.month,
    required this.timezone,
    required this.summary,
    required this.days,
  });

  final String month;
  final String timezone;
  final MonthlyProgressTotals summary;
  final List<MonthlyProgressDay> days;

  factory MonthlyProgressReport.fromJson(Map<String, dynamic> json) {
    return MonthlyProgressReport(
      month: json['month'] as String,
      timezone: json['timezone'] as String,
      summary: MonthlyProgressTotals.fromJson(
        json['summary'] as Map<String, dynamic>,
      ),
      days: (json['days'] as List<dynamic>)
          .map(
            (item) => MonthlyProgressDay.fromJson(
              item as Map<String, dynamic>,
            ),
          )
          .toList(growable: false),
    );
  }
}

class MonthlyProgressTotals {
  const MonthlyProgressTotals({
    required this.completedCount,
    required this.missedCount,
    required this.skippedCount,
    required this.pendingCount,
    required this.lateCount,
    required this.points,
    required this.xpEarned,
    required this.xpReversed,
  });

  final int completedCount;
  final int missedCount;
  final int skippedCount;
  final int pendingCount;
  final int lateCount;
  final int points;
  final int xpEarned;
  final int xpReversed;

  factory MonthlyProgressTotals.fromJson(Map<String, dynamic> json) {
    return MonthlyProgressTotals(
      completedCount: json['completedCount'] as int,
      missedCount: json['missedCount'] as int,
      skippedCount: json['skippedCount'] as int,
      pendingCount: json['pendingCount'] as int,
      lateCount: json['lateCount'] as int,
      points: json['points'] as int,
      xpEarned: json['xpEarned'] as int,
      xpReversed: json['xpReversed'] as int,
    );
  }
}

class MonthlyProgressDay {
  const MonthlyProgressDay({
    required this.date,
    required this.completed,
    required this.missed,
    required this.skipped,
    required this.pending,
    required this.late,
    required this.points,
    required this.xpEarned,
    required this.xpReversed,
  });

  final DateTime date;
  final int completed;
  final int missed;
  final int skipped;
  final int pending;
  final int late;
  final int points;
  final int xpEarned;
  final int xpReversed;

  factory MonthlyProgressDay.fromJson(Map<String, dynamic> json) {
    return MonthlyProgressDay(
      date: DateTime.parse(json['date'] as String),
      completed: json['completed'] as int,
      missed: json['missed'] as int,
      skipped: json['skipped'] as int,
      pending: json['pending'] as int,
      late: json['late'] as int,
      points: json['points'] as int,
      xpEarned: json['xpEarned'] as int,
      xpReversed: json['xpReversed'] as int,
    );
  }
}
