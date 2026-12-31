class ActivityReminder {
  const ActivityReminder({
    required this.id,
    required this.title,
    required this.dueAt,
    this.completedAt,
  });

  final String id;
  final String title;
  final DateTime dueAt;
  final DateTime? completedAt;

  bool get isComplete => completedAt != null;

  bool isMissedAt(DateTime time) => !isComplete && dueAt.isBefore(time);

  ActivityReminder withCompletion(DateTime? value) => ActivityReminder(
    id: id,
    title: title,
    dueAt: dueAt,
    completedAt: value,
  );

  ActivityReminder withDueAt(DateTime value) => ActivityReminder(
    id: id,
    title: title,
    dueAt: value,
    completedAt: completedAt,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'dueAt': dueAt.toIso8601String(),
    'completedAt': completedAt?.toIso8601String(),
  };

  factory ActivityReminder.fromJson(Map<String, dynamic> json) {
    return ActivityReminder(
      id: json['id'] as String,
      title: json['title'] as String,
      dueAt: DateTime.parse(json['dueAt'] as String),
      completedAt: json['completedAt'] == null
          ? null
          : DateTime.parse(json['completedAt'] as String),
    );
  }
}
