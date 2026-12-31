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
      description: 'Your first reminder completed with care.',
      pointsRequired: 30,
    ),
    Reward(
      id: 'mindful-mover',
      title: 'Mindful mover',
      description: 'A growing rhythm of small, kind steps.',
      pointsRequired: 100,
    ),
    Reward(
      id: 'selfcare-champion',
      title: 'Self-care champion',
      description: 'A milestone worth feeling proud of.',
      pointsRequired: 250,
    ),
  ];
}
