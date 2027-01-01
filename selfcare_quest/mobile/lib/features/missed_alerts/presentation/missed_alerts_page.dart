import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/application/selfcare_controller.dart';
import '../../../core/presentation/widgets/selfcare_ui.dart';

class MissedAlertsPage extends StatelessWidget {
  const MissedAlertsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SelfcareController>();
    final missed = controller.missedAt(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('Missed alerts')),
      body: ResponsiveContent(
        applyTopSafeArea: false,
        maxWidth: 900,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageHeading(
              eyebrow: 'No guilt, just a reset',
              title: 'A fresh start',
              subtitle:
                  'Plans change. Pick up where you are and make the next step yours.',
            ),
            const SizedBox(height: 22),
            if (missed.isEmpty)
              const EmptyStateCard(
                icon: Icons.notifications_none_rounded,
                title: 'You are all caught up',
                message:
                    'Missed activities will appear here if a reminder passes. No pressure.',
              )
            else ...[
              SelfcareCard(
                color: AppTheme.peach,
                child: Row(
                  children: [
                    const SoftIcon(
                      icon: Icons.favorite_outline_rounded,
                      background: Colors.white,
                      foreground: Color(0xFFCB7659),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        '${missed.length} ${missed.length == 1 ? 'moment is' : 'moments are'} waiting for a gentle reset.',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ...missed.map(
                (reminder) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SelfcareCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const SoftIcon(
                              icon: Icons.notifications_active_outlined,
                              background: AppTheme.peach,
                              foreground: Color(0xFFCB7659),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    reminder.title,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${formatShortDate(reminder.dueAt)} · ${formatTime(reminder.dueAt)}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => _skip(context, reminder.id),
                            child: const Text('Mark as skipped'),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _reschedule(
                                  context,
                                  reminder.id,
                                  reminder.dueAt,
                                ),
                                child: const Text('Try tomorrow'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.tonal(
                                onPressed: () => _complete(
                                  context,
                                  reminder.id,
                                ),
                                child: const Text('Done now'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _reschedule(
    BuildContext context,
    String id,
    DateTime previousTime,
  ) async {
    final now = DateTime.now();
    final proposed = DateTime(
      now.year,
      now.month,
      now.day,
      previousTime.hour,
      previousTime.minute,
    ).add(const Duration(days: 1));
    await _run(
      context,
      () => context.read<SelfcareController>().rescheduleReminder(id, proposed),
      'Could not reschedule activity',
    );
  }

  Future<void> _complete(BuildContext context, String id) async {
    await _run(
      context,
      () => context.read<SelfcareController>().setReminderComplete(id, true),
      'Could not complete activity',
    );
  }

  Future<void> _skip(BuildContext context, String id) async {
    await _run(
      context,
      () => context.read<SelfcareController>().skipReminder(id),
      'Could not skip activity',
    );
  }

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
    String message,
  ) async {
    try {
      await action();
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Your plan is updated.')));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$message: $error')));
      }
    }
  }
}
