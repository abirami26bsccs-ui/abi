import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/application/selfcare_controller.dart';
import '../../../core/presentation/widgets/selfcare_ui.dart';

Future<void> showReminderEditor(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const _ReminderEditorSheet(),
  );
}

class _ReminderEditorSheet extends StatefulWidget {
  const _ReminderEditorSheet();

  @override
  State<_ReminderEditorSheet> createState() => _ReminderEditorSheetState();
}

class _ReminderEditorSheetState extends State<_ReminderEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  DateTime _scheduledAt = DateTime.now().add(const Duration(hours: 1));
  String _recurrenceRule = 'once';
  bool _isSaving = false;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dateLabel =
        '${formatShortDate(_scheduledAt)} · ${formatTime(_scheduledAt)}';

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        12,
        22,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD7D2E2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Create a gentle reminder',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Choose one small thing you want to make time for.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _titleController,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Activity',
                  hintText: 'e.g. Take a mindful walk',
                  prefixIcon: Icon(Icons.favorite_border_rounded),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Add an activity'
                    : null,
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _chooseDateTime,
                icon: const Icon(Icons.calendar_month_rounded),
                label: Text(dateLabel),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _recurrenceRule,
                decoration: const InputDecoration(
                  labelText: 'Repeat',
                  prefixIcon: Icon(Icons.repeat_rounded),
                ),
                items: const [
                  DropdownMenuItem(value: 'once', child: Text('Does not repeat')),
                  DropdownMenuItem(value: 'daily', child: Text('Every day')),
                  DropdownMenuItem(
                    value: 'weekdays',
                    child: Text('Weekdays'),
                  ),
                  DropdownMenuItem(value: 'weekly', child: Text('Every week')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _recurrenceRule = value);
                },
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSaving ? null : _save,
                  child: Text(_isSaving ? 'Saving…' : 'Save reminder'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _chooseDateTime() async {
    final today = DateTime.now();
    final firstSelectableDate = DateTime(today.year, today.month, today.day);
    final initialDate = _scheduledAt.isBefore(firstSelectableDate)
        ? firstSelectableDate
        : _scheduledAt;
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstSelectableDate,
      lastDate: firstSelectableDate.add(const Duration(days: 365)),
    );
    if (!mounted || date == null) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt),
    );
    if (!mounted || time == null) return;

    setState(() {
      _scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      await context.read<SelfcareController>().addReminder(
        _titleController.text,
        _scheduledAt,
        recurrenceRule: _recurrenceRule,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save reminder: $error')),
        );
      }
    }
  }
}
