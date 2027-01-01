class Reward {
  const Reward({
    required this.id,
    required this.title,
    required this.description,
    required this.pointsRequired,
    this.unlocked = false,
    this.claimed = false,
  });

  final String id;
  final String title;
  final String description;
  final int pointsRequired;
  final bool unlocked;
  final bool claimed;

  Reward copyWith({bool? unlocked, bool? claimed}) {
    return Reward(
      id: id,
      title: title,
      description: description,
      pointsRequired: pointsRequired,
      unlocked: unlocked ?? this.unlocked,
      claimed: claimed ?? this.claimed,
    );
  }

  factory Reward.fromJson(Map<String, dynamic> json) {
    return Reward(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      pointsRequired: json['pointsRequired'] as int,
      unlocked: json['unlocked'] as bool,
      claimed: json['claimed'] as bool,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'pointsRequired': pointsRequired,
    'unlocked': unlocked,
    'claimed': claimed,
  };
}
