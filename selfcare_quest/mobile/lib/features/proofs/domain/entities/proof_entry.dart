class ProofEntry {
  const ProofEntry({
    required this.id,
    required this.title,
    required this.filePath,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String filePath;
  final DateTime createdAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'filePath': filePath,
    'createdAt': createdAt.toIso8601String(),
  };

  factory ProofEntry.fromJson(Map<String, dynamic> json) {
    return ProofEntry(
      id: json['id'] as String,
      title: json['title'] as String,
      filePath: json['filePath'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
