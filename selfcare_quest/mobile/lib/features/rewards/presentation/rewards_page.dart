import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/application/selfcare_controller.dart';
import '../../../core/presentation/widgets/selfcare_ui.dart';
import '../domain/entities/reward.dart';

class RewardsPage extends StatelessWidget {
  const RewardsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SelfcareController>();
    final rewards = controller.snapshot.rewards;
    Reward? nextReward;
    for (final reward in rewards) {
      if (!reward.claimed) {
        nextReward = reward;
        break;
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Rewards')),
      body: ResponsiveContent(
        applyTopSafeArea: false,
        maxWidth: 900,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageHeading(
              eyebrow: 'Celebrate every step',
              title: 'Your rewards',
              subtitle: 'Turn completed activities into badges you can keep.',
            ),
            const SizedBox(height: 20),
            SelfcareCard(
              color: AppTheme.lavenderSoft,
              child: Row(
                children: [
                  const SoftIcon(
                    icon: Icons.stars_rounded,
                    size: 58,
                    background: Colors.white,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${controller.points} points',
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          nextReward == null
                              ? rewards.isEmpty
                                    ? 'Milestones will appear here when they are available.'
                                    : 'Every badge is yours. Keep caring for yourself.'
                              : '${(nextReward.pointsRequired - controller.points).clamp(0, nextReward.pointsRequired)} more points to ${nextReward.title}.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const SectionTitle(title: 'Milestones'),
            const SizedBox(height: 12),
            if (rewards.isEmpty)
              const EmptyStateCard(
                icon: Icons.workspace_premium_outlined,
                title: 'No milestones yet',
                message:
                    'Your available rewards will show up here when they are ready.',
              )
            else
              ...rewards.map((reward) {
                final claimed = reward.claimed ||
                    controller.snapshot.claimedRewardIds.contains(reward.id);
                final unlocked = reward.unlocked;
                final progress = (controller.points / reward.pointsRequired)
                    .clamp(0.0, 1.0)
                    .toDouble();

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SelfcareCard(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            SoftIcon(
                              icon: claimed
                                  ? Icons.workspace_premium_rounded
                                  : unlocked
                                  ? Icons.emoji_events_rounded
                                  : Icons.lock_outline_rounded,
                              background: claimed
                                  ? AppTheme.mint
                                  : AppTheme.lavenderSoft,
                              foreground: claimed
                                  ? const Color(0xFF4A9A72)
                                  : AppTheme.lavender,
                              size: 54,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    reward.title,
                                    style: Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    reward.description,
                                    style: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 7,
                                  backgroundColor: AppTheme.lavenderSoft,
                                  color: AppTheme.lavender,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              '${controller.points.clamp(0, reward.pointsRequired)} / ${reward.pointsRequired}',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: claimed
                              ? OutlinedButton.icon(
                                  onPressed: null,
                                  icon: const Icon(Icons.check_rounded),
                                  label: const Text('Claimed'),
                                )
                              : FilledButton.tonal(
                                  onPressed: unlocked
                                      ? () => _claim(context, reward)
                                      : null,
                                  child: Text(
                                    unlocked
                                        ? 'Claim badge'
                                        : '${reward.pointsRequired - controller.points} points to unlock',
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 12),
            const Text(
              'Points are earned by completing your own activity reminders. '
              'A badge is a personal milestone, not a competition.',
              style: TextStyle(color: AppTheme.muted, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _claim(BuildContext context, Reward reward) async {
    try {
      await context.read<SelfcareController>().claimReward(reward);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${reward.title} badge added to your journey.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not claim badge: $error')));
      }
    }
  }
}
