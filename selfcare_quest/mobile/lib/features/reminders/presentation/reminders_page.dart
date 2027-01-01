import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/application/selfcare_controller.dart';
import '../../../core/presentation/widgets/selfcare_ui.dart';
import '../../../platform/sound/system_sound_player.dart';
import '../../missed_alerts/presentation/missed_alerts_page.dart';
import '../domain/entities/activity_reminder.dart';
import 'reminder_editor_sheet.dart';

class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key});

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  _ReminderFilter _filter = _ReminderFilter.all;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SelfcareController>();
    final now = DateTime.now();
    final missedCount = controller.missedAt(now).length;
    final reminders = controller.reminders.where((reminder) {
      return switch (_filter) {
        _ReminderFilter.all => true,
        _ReminderFilter.upcoming =>
          !reminder.isComplete &&
              !reminder.isSkipped &&
              !reminder.isMissedAt(now),
        _ReminderFilter.completed => reminder.isComplete,
        _ReminderFilter.skipped => reminder.isSkipped,
      };
    }).toList(growable: false);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showReminderEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New activity'),
      ),
      body: ResponsiveContent(
        maxWidth: 900,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageHeading(
              eyebrow: 'Your daily rhythm',
              title: 'Activity reminders',
              subtitle: 'Gentle plans, made at your pace.',
            ),
            const SizedBox(height: 20),
            _SummaryStrip(
              total: controller.reminders.length,
              missed: missedCount,
              completed: controller.completedCount,
            ),
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => const MissedAlertsPage(),
                ),
              ),
              icon: const Icon(Icons.notifications_active_outlined),
              label: Text(
                missedCount > 0
                    ? 'Review missed alerts ($missedCount)'
                    : 'Review missed alerts',
              ),
              style: TextButton.styleFrom(
                foregroundColor:
                    missedCount > 0 ? AppTheme.peachInk : AppTheme.lavender,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _FilterChip(
                  label: 'All',
                  selected: _filter == _ReminderFilter.all,
                  onTap: () => setState(() => _filter = _ReminderFilter.all),
                ),
                _FilterChip(
                  label: 'Upcoming',
                  selected: _filter == _ReminderFilter.upcoming,
                  onTap: () =>
                      setState(() => _filter = _ReminderFilter.upcoming),
                ),
                _FilterChip(
                  label: 'Completed',
                  selected: _filter == _ReminderFilter.completed,
                  onTap: () =>
                      setState(() => _filter = _ReminderFilter.completed),
                ),
                _FilterChip(
                  label: 'Skipped',
                  selected: _filter == _ReminderFilter.skipped,
                  onTap: () => setState(() => _filter = _ReminderFilter.skipped),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (reminders.isEmpty)
              EmptyStateCard(
                icon: _filter == _ReminderFilter.completed
                    ? Icons.task_alt_rounded
                    : Icons.event_note_rounded,
                title: _filter == _ReminderFilter.completed
                    ? 'Your wins will show up here'
                    : _filter == _ReminderFilter.skipped
                    ? 'No skipped activities'
                    : 'Start with one small intention',
                message: _filter == _ReminderFilter.completed
                    ? 'Complete an activity and it will be added to your progress.'
                    : _filter == _ReminderFilter.skipped
                    ? 'Activities you choose to skip will appear here.'
                    : 'Create a reminder that makes caring for yourself easier.',
                action: _filter == _ReminderFilter.all
                    ? FilledButton.icon(
                        onPressed: () => showReminderEditor(context),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Create reminder'),
                      )
                    : null,
              )
            else
              ...reminders.map(
                (reminder) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ReminderTile(
                    reminder: reminder,
                    onComplete: (complete) =>
                        _setComplete(controller, reminder.id, complete),
                    onSkip: () => _runAction(
                      () => controller.skipReminder(reminder.id),
                      'Could not skip activity',
                    ),
                    onReschedule: () => _reschedule(controller, reminder),
                    onDelete: () => _confirmDelete(reminder.id),
                  ),
                ),
              ),
            const SizedBox(height: 76),
          ],
        ),
      ),
    );
  }

  Future<void> _setComplete(
    SelfcareController controller,
    String id,
    bool complete,
  ) async {
    try {
      await controller.setReminderComplete(id, complete);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update activity: $error')),
        );
      }
      return;
    }

    if (complete && controller.snapshot.soundsEnabled) {
      try {
        await const SystemSoundPlayer().playClick(enabled: true);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Activity saved, but sound failed: $error')),
          );
        }
      }
    }
  }

  Future<void> _reschedule(
    SelfcareController controller,
    ActivityReminder reminder,
  ) async {
    final today = DateTime.now();
    final firstDate = DateTime(today.year, today.month, today.day);
    final initialDate =
        reminder.dueAt.isBefore(firstDate) ? firstDate : reminder.dueAt;
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: firstDate.add(const Duration(days: 365)),
    );
    if (!mounted || date == null) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(reminder.dueAt),
    );
    if (!mounted || time == null) return;

    final nextDue = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    await _runAction(
      () => controller.rescheduleReminder(reminder.id, nextDue),
      'Could not reschedule activity',
    );
  }

  Future<void> _confirmDelete(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this activity?'),
        content: const Text('This activity will also be removed from progress.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final controller = context.read<SelfcareController>();
    await _runAction(
      () => controller.removeReminder(id),
      'Could not remove activity',
    );
  }

  Future<void> _runAction(Future<void> Function() action, String message) async {
    try {
      await action();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$message: $error')));
      }
    }
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({
    required this.total,
    required this.missed,
    required this.completed,
  });

  final int total;
  final int missed;
  final int completed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _SummaryValue(label: 'Activities', value: '$total'),
        const SizedBox(width: 10),
        _SummaryValue(
          label: 'Done',
          value: '$completed',
          color: AppTheme.mint,
        ),
        const SizedBox(width: 10),
        _SummaryValue(
          label: 'Missed',
          value: '$missed',
          color: missed > 0 ? AppTheme.peach : AppTheme.lavenderSoft,
        ),
      ],
    );
  }
}

class _SummaryValue extends StatelessWidget {
  const _SummaryValue({
    required this.label,
    required this.value,
    this.color = AppTheme.lavenderSoft,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 2),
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

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.lavenderSoft,
      backgroundColor: AppTheme.cardColor(context),
      labelStyle: TextStyle(
        color: selected ? AppTheme.lavender : AppTheme.muted,
        fontWeight: FontWeight.w700,
      ),
      side: BorderSide(
        color: selected ? Colors.transparent : AppTheme.cardBorderColor(context),
      ),
    );
  }
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({
    required this.reminder,
    required this.onComplete,
    required this.onSkip,
    required this.onReschedule,
    required this.onDelete,
  });

  final ActivityReminder reminder;
  final ValueChanged<bool> onComplete;
  final VoidCallback onSkip;
  final VoidCallback onReschedule;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final missed = reminder.isMissedAt(DateTime.now());
    final subtitle = reminder.isComplete
        ? 'Completed ${formatShortDate(reminder.completedAt!)}'
        : '${formatShortDate(reminder.dueAt)} · ${formatTime(reminder.dueAt)}';
    final repeatLabel = switch (reminder.recurrenceRule) {
      'daily' => 'Repeats every day',
      'weekdays' => 'Repeats on weekdays',
      'weekly' => 'Repeats every week',
      _ => null,
    };

    return SelfcareCard(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      child: Row(
        children: [
          Checkbox(
            value: reminder.isComplete,
            onChanged: (value) => onComplete(value ?? false),
            activeColor: AppTheme.mintInk,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reminder.title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    decoration: reminder.isComplete
                        ? TextDecoration.lineThrough
                        : null,
                    color: reminder.isComplete ? AppTheme.muted : null,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  missed && !reminder.isComplete ? 'Missed · $subtitle' : subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: missed && !reminder.isComplete
                        ? AppTheme.peachInk
                        : AppTheme.muted,
                  ),
                  if (repeatLabel != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      repeatLabel,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTheme.lavender,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Activity options',
            onSelected: (value) {
              if (value == 'reschedule') onReschedule();
              if (value == 'delete') onDelete();
              if (value == 'skip') onSkip();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'skip',
                child: Text('Mark as skipped'),
              ),
              PopupMenuItem(
                value: 'reschedule',
                child: Text('Reschedule'),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Text('Remove activity'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _ReminderFilter { all, upcoming, completed, skipped }
