import 'package:clock/clock.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/work_schedule.dart';

class ProjectDeadlineField extends StatelessWidget {
  const ProjectDeadlineField({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final DateTime? value;
  final ValueChanged<DateTime?>? onChanged;

  Future<void> _selectDate(BuildContext context, DateTime? local) async {
    final now = clock.now();
    final sriLanka = WorkSchedule.local(now);
    final today = DateUtils.dateOnly(sriLanka);
    bool available(DateTime day) => WorkSchedule.canSetDeadlineOn(day, now);
    var firstAvailable = today;
    while (!available(firstAvailable)) {
      firstAvailable = DateUtils.addDaysToDate(firstAvailable, 1);
    }
    final date = await showDatePicker(
      context: context,
      currentDate: today,
      initialDate: local != null && available(local) ? local : firstAvailable,
      firstDate: today,
      lastDate: DateTime(2200),
      selectableDayPredicate: available,
      helpText: 'Project deadline date',
    );
    if (date == null || !context.mounted) return;
    final existing = value;
    if (existing != null &&
        DateUtils.isSameDay(date, local) &&
        WorkSchedule.isValidDeadline(existing, clock.now())) {
      return;
    }
    if (!WorkSchedule.canSetDeadlineOn(date, clock.now())) {
      _showUnavailable(context);
      return;
    }
    onChanged?.call(WorkSchedule.officeClose(date));
  }

  Future<void> _selectTime(BuildContext context, DateTime day) async {
    final minutes = WorkSchedule.deadlineMinutes(day, clock.now());
    if (minutes.isEmpty) {
      _showUnavailable(context);
      return;
    }
    final selected = day.hour * 60 + day.minute;
    final minute = await showDialog<int>(
      context: context,
      builder: (_) => _DeadlineTimeDialog(
        minutes: minutes,
        initial: minutes.contains(selected) ? selected : minutes.first,
      ),
    );
    if (minute == null || !context.mounted) return;
    final deadline = WorkSchedule.atMinute(day, minute);
    if (!WorkSchedule.isValidDeadline(deadline, clock.now())) {
      _showUnavailable(context);
      return;
    }
    onChanged?.call(deadline);
  }

  void _showUnavailable(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Choose a future time during office hours.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final local = value == null ? null : WorkSchedule.local(value!);
    final enabled = onChanged != null;
    final dateField = _field(
      label: 'Date',
      icon: Icons.calendar_today_outlined,
      text: local == null
          ? 'Choose date'
          : DateFormat('MMM d, y').format(local),
      onTap: enabled ? () => _selectDate(context, local) : null,
    );
    final timeField = _field(
      label: 'Time',
      icon: Icons.schedule_outlined,
      text: local == null
          ? 'Select date first'
          : DateFormat('h:mm a').format(local),
      onTap: enabled && local != null
          ? () => _selectTime(context, local)
          : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Deadline (optional)',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            if (local != null)
              TextButton(
                onPressed: enabled ? () => onChanged?.call(null) : null,
                child: const Text('Clear deadline'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            if (constraints.maxWidth < 320 * textScale) {
              return Column(
                children: [dateField, const SizedBox(height: 12), timeField],
              );
            }
            return Row(
              children: [
                Expanded(child: dateField),
                const SizedBox(width: 12),
                Expanded(child: timeField),
              ],
            );
          },
        ),
        const SizedBox(height: 6),
        Text('Sri Lanka time', style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  Widget _field({
    required String label,
    required IconData icon,
    required String text,
    required VoidCallback? onTap,
  }) => Semantics(
    button: true,
    enabled: onTap != null,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          floatingLabelBehavior: FloatingLabelBehavior.always,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 14,
          ),
          enabled: onTap != null,
        ),
        child: Row(
          children: [
            Icon(icon, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DeadlineTimeDialog extends StatefulWidget {
  const _DeadlineTimeDialog({required this.minutes, required this.initial});

  final List<int> minutes;
  final int initial;

  @override
  State<_DeadlineTimeDialog> createState() => _DeadlineTimeDialogState();
}

class _DeadlineTimeDialogState extends State<_DeadlineTimeDialog> {
  late int _selected = widget.initial;

  @override
  Widget build(BuildContext context) {
    final hour = _selected ~/ 60;
    final hours = {for (final minute in widget.minutes) minute ~/ 60};
    final minutes = widget.minutes.where((minute) => minute ~/ 60 == hour);
    return AlertDialog(
      scrollable: true,
      title: const Text('Deadline time'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<int>(
            initialValue: hour,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Hour'),
            items: [
              for (final hour in hours)
                DropdownMenuItem(
                  value: hour,
                  child: Text(
                    DateFormat('h a').format(DateTime(2000, 1, 1, hour)),
                  ),
                ),
            ],
            onChanged: (hour) {
              if (hour == null) return;
              final candidate = hour * 60 + _selected % 60;
              setState(() {
                _selected = widget.minutes.contains(candidate)
                    ? candidate
                    : widget.minutes.firstWhere(
                        (minute) => minute ~/ 60 == hour,
                      );
              });
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            key: ValueKey(hour),
            initialValue: _selected,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Minute'),
            items: [
              for (final minute in minutes)
                DropdownMenuItem(
                  value: minute,
                  child: Text((minute % 60).toString().padLeft(2, '0')),
                ),
            ],
            onChanged: (minute) {
              if (minute != null) setState(() => _selected = minute);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _selected),
          child: const Text('Set time'),
        ),
      ],
    );
  }
}
