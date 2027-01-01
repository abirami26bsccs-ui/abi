import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/application/selfcare_controller.dart';
import '../../../core/domain/monthly_progress_report.dart';
import '../../../core/presentation/widgets/selfcare_ui.dart';

class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SelfcareController>();
    final progress = controller.snapshot.progress;
    final weeklyCounts = progress.weeklyCounts;
    final todayCompleted = weeklyCounts.isEmpty ? 0 : weeklyCounts.last.count;
    final chartMaximum = weeklyCounts.fold<int>(
      0,
      (max, value) => value.count > max ? value.count : max,
    );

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
                      value: '${progress.streak}',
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
            _MonthlyProgressPanel(
              loadReport: controller.loadMonthlyProgress,
            ),
            const SizedBox(height: 26),
            const SectionTitle(title: 'Activity outcomes'),
            const SizedBox(height: 12),
            SelfcareCard(
              child: Row(
                children: [
                  _OutcomeCount(
                    label: 'Missed',
                    value: progress.missedCount,
                    color: AppTheme.peachInk,
                  ),
                  _OutcomeCount(
                    label: 'Skipped',
                    value: progress.skippedCount,
                    color: AppTheme.muted,
                  ),
                  _OutcomeCount(
                    label: 'Late',
                    value: progress.lateCount,
                    color: AppTheme.lavender,
                  ),
                ],
              ),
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
                      children: weeklyCounts.map((dayProgress) {
                        final count = dayProgress.count;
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
                                  _weekday(dayProgress.date.weekday),
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(color: AppTheme.muted),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(growable: false),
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
                          '${progress.proofCount} ${progress.proofCount == 1 ? 'moment' : 'moments'} saved as proof of care.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${progress.proofCount}',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: AppTheme.lavender,
                    ),
                  ),
                ],
              ),
            ),
            if (progress.completedCount == 0 && progress.proofCount == 0) ...[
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

  static String _weekday(int weekday) {
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return labels[weekday - 1];
  }
}

class _MonthlyProgressPanel extends StatefulWidget {
  const _MonthlyProgressPanel({required this.loadReport});

  final Future<MonthlyProgressReport> Function(DateTime month) loadReport;

  @override
  State<_MonthlyProgressPanel> createState() => _MonthlyProgressPanelState();
}

class _MonthlyProgressPanelState extends State<_MonthlyProgressPanel> {
  late DateTime _month;
  late Future<MonthlyProgressReport> _report;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _report = widget.loadReport(_month);
  }

  void _changeMonth(int offset) {
    final next = DateTime(_month.year, _month.month + offset);
    final now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month))) return;
    setState(() {
      _month = next;
      _report = widget.loadReport(_month);
    });
  }

  @override
  Widget build(BuildContext context) {
    final monthLabel = MaterialLocalizations.of(context).formatMonthYear(_month);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle(title: 'Monthly report'),
        const SizedBox(height: 12),
        SelfcareCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    onPressed: () => _changeMonth(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      monthLabel,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    onPressed: DateTime.now().year == _month.year &&
                            DateTime.now().month == _month.month
                        ? null
                        : () => _changeMonth(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              FutureBuilder<MonthlyProgressReport>(
                future: _report,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: LinearProgressIndicator(),
                    );
                  }
                  if (snapshot.hasError) {
                    return Text(
                      'Monthly report unavailable: ${snapshot.error}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.peachInk,
                      ),
                    );
                  }

                  final report = snapshot.requireData;
                  final totals = report.summary;
                  if (totals.completedCount == 0 &&
                      totals.missedCount == 0 &&
                      totals.skippedCount == 0 &&
                      totals.pendingCount == 0 &&
                      totals.points == 0 &&
                      totals.xpEarned == 0 &&
                      totals.xpReversed == 0) {
                    return Text(
                      'No activity recorded for this month yet. '
                      'Timezone: ${report.timezone}.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.muted,
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${totals.completedCount} completed · '
                        '${totals.missedCount} missed · '
                        '${totals.skippedCount} skipped · '
                        '${totals.pendingCount} pending',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${totals.lateCount} completed late · '
                        '${totals.xpEarned} XP earned · '
                        '${totals.xpReversed} XP reversed · '
                        '${totals.points} net points',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.muted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Dates use ${report.timezone}.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.muted,
                        ),
                      ),
                      ...report.days
                          .where(
                            (day) =>
                                day.completed > 0 ||
                                day.missed > 0 ||
                                day.skipped > 0 ||
                                day.pending > 0 ||
                                day.points != 0,
                          )
                          .map(
                            (day) => Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                '${formatShortDate(day.date)} · '
                                '${day.completed} completed, ${day.missed} missed, '
                                '${day.skipped} skipped · ${day.points} points',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OutcomeCount extends StatelessWidget {
  const _OutcomeCount({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            '$value',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppTheme.muted),
          ),
        ],
      ),
    );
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
