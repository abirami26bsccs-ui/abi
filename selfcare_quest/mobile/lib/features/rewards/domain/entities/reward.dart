class Reward {
  const Reward({
    required this.id,
    required this.title,
    required this.description,
    required this.pointsRequired,
  });

  final String id;
  final String title;
  final String description;
  final int pointsRequired;
}

abstract final class RewardCatalog {
  static const items = [
    Reward(
      id: 'calm-starter',
      title: 'Calm starter',
      description: 'Complete 3 activities with care.',
      pointsRequired: 30,
    ),
    Reward(
      id: 'mindful-mover',
      title: 'Mindful mover',
      description: 'Earn 100 points from steady, kind steps.',
      pointsRequired: 100,
    ),
    Reward(
      id: 'selfcare-champion',
      title: 'Self-care champion',
      description: 'Reach 250 points on your journey.',
      pointsRequired: 250,
    ),
  ];
}
