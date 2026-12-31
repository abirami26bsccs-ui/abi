import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/application/selfcare_controller.dart';
import '../../../core/presentation/widgets/selfcare_ui.dart';

class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SelfcareController>();
    final now = DateTime.now();
    final completed = controller.reminders
        .where((reminder) => reminder.completedAt != null)
        .toList(growable: false);
    final todayCompleted = completed
        .where((reminder) => isSameDay(reminder.completedAt!, now))
        .length;
    final weeklyCounts = List.generate(7, (index) {
      final day = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: 6 - index));
      return completed
          .where((reminder) => isSameDay(reminder.completedAt!, day))
          .length;
    });
    final activeDays = completed
        .map((reminder) {
          final date = reminder.completedAt!;
          return DateTime(date.year, date.month, date.day);
        })
        .toSet();
    final streak = _currentStreak(activeDays, now);
    final chartMaximum = weeklyCounts.fold<int>(0, (max, value) => value > max ? value : max);

    return Scaffold(
      body: ResponsiveContent(
        maxWidth: 900,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageHeading(
              eyebrow: 'Look how far you have come',
              title: 'Your progress',
              subtitle: 'Every small step still counts.',
            ),
            const SizedBox(height: 22),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth > 580;
                final width = wide
                    ? (constraints.maxWidth - 24) / 3
                    : (constraints.maxWidth - 12) / 2;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _MetricCard(
                      width: width,
                      icon: Icons.check_circle_rounded,
                      label: 'Activities done',
                      value: '${controller.completedCount}',
                      background: AppTheme.lavenderSoft,
                    ),
                    _MetricCard(
                      width: width,
                      icon: Icons.local_fire_department_rounded,
                      label: 'Day streak',
                      value: '$streak',
                      background: AppTheme.peach,
                    ),
                    _MetricCard(
                      width: wide ? width : constraints.maxWidth,
                      icon: Icons.stars_rounded,
                      label: 'Quest points',
                      value: '${controller.points}',
                      background: AppTheme.mint,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 26),
            const SectionTitle(title: 'The last seven days'),
            const SizedBox(height: 12),
            SelfcareCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'You completed $todayCompleted ${todayCompleted == 1 ? 'activity' : 'activities'} today.',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    height: 140,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: List.generate(7, (index) {
                        final day = DateTime(
                          now.year,
                          now.month,
                          now.day,
                        ).subtract(Duration(days: 6 - index));
                        final count = weeklyCounts[index];
                        final barHeight = count == 0 || chartMaximum == 0
                            ? 6.0
                            : 12.0 + 72.0 * count / chartMaximum;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Column(
                              children: [
                                Text(
                                  '$count',
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(color: AppTheme.muted),
                                ),
                                const SizedBox(height: 8),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 280,
                                      ),
                                      width: 22,
                                      height: barHeight,
                                      decoration: BoxDecoration(
                                        color: count == 0
                                            ? const Color(0xFFEDEAF3)
                                            : AppTheme.lavender,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _weekday(day.weekday),
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(color: AppTheme.muted),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SelfcareCard(
              color: AppTheme.lavenderSoft,
              child: Row(
                children: [
                  const SoftIcon(
                    icon: Icons.photo_camera_back_rounded,
                    background: Colors.white,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Moments captured',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${controller.proofs.length} ${controller.proofs.length == 1 ? 'moment' : 'moments'} saved as proof of care.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${controller.proofs.length}',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: AppTheme.lavender,
                    ),
                  ),
                ],
              ),
            ),
            if (completed.isEmpty && controller.proofs.isEmpty) ...[
              const SizedBox(height: 18),
              const EmptyStateCard(
                icon: Icons.trending_up_rounded,
                title: 'Your story starts with one step',
                message:
                    'Add an activity reminder, then check it off when you complete it. Your progress will grow here.',
              ),
            ],
          ],
        ),
      ),
    );
  }

  static int _currentStreak(Set<DateTime> activeDays, DateTime now) {
    var cursor = DateTime(now.year, now.month, now.day);
    if (!activeDays.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while (activeDays.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static String _weekday(int weekday) {
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return labels[weekday - 1];
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.background,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: SelfcareCard(
        color: background,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppTheme.lavender),
            const SizedBox(height: 12),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppTheme.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
