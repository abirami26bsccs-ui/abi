import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/application/selfcare_controller.dart';
import '../../../core/presentation/widgets/selfcare_ui.dart';
import '../../missed_alerts/presentation/missed_alerts_page.dart';
import '../../proofs/presentation/proof_upload_page.dart';
import '../../rewards/presentation/rewards_page.dart';
import '../../sound_settings/presentation/sound_settings_page.dart';
import 'dashboard_greeting.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({required this.onSelectTab, super.key});

  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SelfcareController>();
    final now = DateTime.now();
    final todayReminders = controller.reminders
        .where((reminder) => isSameDay(reminder.dueAt, now))
        .toList(growable: false);
    final completedToday = todayReminders
        .where((reminder) => reminder.isComplete)
        .length;
    final completion = todayReminders.isEmpty
        ? 0.0
        : completedToday / todayReminders.length;

    return Scaffold(
      body: ResponsiveContent(
        maxWidth: 900,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const DashboardGreeting(),
            const SizedBox(height: 10),
            Text(
              'A little care goes a long way.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: AppTheme.muted,
              ),
            ),
            const SizedBox(height: 24),
            _DailyRhythmCard(
              completed: completedToday,
              total: todayReminders.length,
              progress: completion,
              onTap: () => onSelectTab(1),
            ),
            const SizedBox(height: 24),
            SectionTitle(
              title: 'Your next steps',
              actionLabel: 'See all',
              onAction: () => onSelectTab(1),
            ),
            const SizedBox(height: 12),
            if (todayReminders.isEmpty)
              EmptyStateCard(
                icon: Icons.spa_outlined,
                title: 'Make room for a small win',
                message:
                    'Add an activity reminder and make a little time for yourself.',
                action: FilledButton.tonalIcon(
                  onPressed: () => onSelectTab(1),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add an activity'),
                ),
              )
            else
              ...todayReminders.take(3).map(
                (reminder) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SelfcareCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    onTap: () => onSelectTab(1),
                    child: Row(
                      children: [
                        Icon(
                          reminder.isComplete
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: reminder.isComplete
                              ? const Color(0xFF58A881)
                              : AppTheme.lavender,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            reminder.title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Text(
                          formatTime(reminder.dueAt),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 22),
            SectionTitle(title: 'Explore your journey'),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth > 600 ? 4 : 2;
                final itemWidth =
                    (constraints.maxWidth - (columns - 1) * 12) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _ExploreAction(
                      width: itemWidth,
                      icon: Icons.photo_camera_back_rounded,
                      label: 'Add proof',
                      color: AppTheme.lavenderSoft,
                      onTap: () => _open(context, const ProofUploadPage()),
                    ),
                    _ExploreAction(
                      width: itemWidth,
                      icon: Icons.notifications_active_rounded,
                      label: 'Missed alerts',
                      color: AppTheme.peach,
                      onTap: () => _open(context, const MissedAlertsPage()),
                    ),
                    _ExploreAction(
                      width: itemWidth,
                      icon: Icons.workspace_premium_rounded,
                      label: 'Rewards',
                      color: AppTheme.mint,
                      onTap: () => _open(context, const RewardsPage()),
                    ),
                    _ExploreAction(
                      width: itemWidth,
                      icon: Icons.graphic_eq_rounded,
                      label: 'Sound',
                      color: const Color(0xFFFFF4D9),
                      onTap: () => _open(context, const SoundSettingsPage()),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (context) => page),
    );
  }
}

class _DailyRhythmCard extends StatelessWidget {
  const _DailyRhythmCard({
    required this.completed,
    required this.total,
    required this.progress,
    required this.onTap,
  });

  final int completed;
  final int total;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return SelfcareCard(
      color: AppTheme.lavenderSoft,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 420;
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${weekdays[today.weekday - 1]}, ${months[today.month - 1]} ${today.day}',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppTheme.lavender,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                total == 0 ? 'Set your rhythm' : 'Today is yours to shape',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                total == 0
                    ? 'Create a gentle reminder for something that feels good.'
                    : '$completed of $total activities complete',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          );

          final indicator = SizedBox(
            width: 86,
            height: 86,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: total == 0 ? 0 : progress,
                  strokeWidth: 8,
                  strokeCap: StrokeCap.round,
                  backgroundColor: Colors.white,
                  valueColor: const AlwaysStoppedAnimation(AppTheme.lavender),
                ),
                Center(
                  child: Icon(
                    total > 0 && completed == total
                        ? Icons.favorite_rounded
                        : Icons.spa_rounded,
                    color: AppTheme.lavender,
                    size: 29,
                  ),
                ),
              ],
            ),
          );

          if (compact) {
            return Row(
              children: [
                Expanded(child: copy),
                const SizedBox(width: 14),
                indicator,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: copy),
              const SizedBox(width: 24),
              indicator,
            ],
          );
        },
      ),
    );
  }
}

class _ExploreAction extends StatelessWidget {
  const _ExploreAction({
    required this.width,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: SelfcareCard(
        color: color,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, color: AppTheme.ink),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
