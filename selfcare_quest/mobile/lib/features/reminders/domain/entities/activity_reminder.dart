class ActivityReminder {
  const ActivityReminder({
    required this.id,
    required this.title,
    required this.dueAt,
    this.completedAt,
    this.status,
    this.completionMethod,
    this.recurrenceRule = 'once',
    this.timezone = 'UTC',
  });

  final String id;
  final String title;
  final DateTime dueAt;
  final DateTime? completedAt;
  final String? status;
  final String? completionMethod;
  final String recurrenceRule;
  final String timezone;

  bool get isComplete => completedAt != null || status == 'completed';

  bool get isSkipped => status == 'skipped';

  bool isMissedAt(DateTime time) =>
      !isComplete && !isSkipped && dueAt.isBefore(time);

  ActivityReminder withCompletion(DateTime? value) => ActivityReminder(
    id: id,
    title: title,
    dueAt: dueAt,
    completedAt: value,
    status: value == null ? 'pending' : 'completed',
    completionMethod: completionMethod,
    recurrenceRule: recurrenceRule,
    timezone: timezone,
  );

  ActivityReminder withDueAt(DateTime value) => ActivityReminder(
    id: id,
    title: title,
    dueAt: value,
    completedAt: completedAt,
    status: status,
    completionMethod: completionMethod,
    recurrenceRule: recurrenceRule,
    timezone: timezone,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'dueAt': dueAt.toIso8601String(),
    'completedAt': completedAt?.toIso8601String(),
    'status': status,
    'completionMethod': completionMethod,
    'recurrenceRule': recurrenceRule,
    'timezone': timezone,
  };

  factory ActivityReminder.fromJson(Map<String, dynamic> json) {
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
}
