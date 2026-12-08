import 'package:calendar_date_picker2/calendar_date_picker2.dart';
import 'package:clock/clock.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    as flutter
    show ColorScheme, Theme, ThemeData;
import 'package:material_ui/material_ui.dart';

import '../models/task_schedule.dart';
import '../models/work_schedule.dart';
import 'helper_function.dart';

typedef TaskDates = ({DateTime start, DateTime end});

String formatTaskDates(
  DateTime start,
  DateTime end,
  String Function(DateTime) format,
) {
  final firstDay = taskCalendarDate(start);
  final lastDay = taskCalendarDate(end);
  return firstDay == lastDay
      ? format(firstDay)
      : '${format(firstDay)} - ${format(lastDay)}';
}

class TaskDateField extends StatelessWidget {
  const TaskDateField({
    super.key,
    this.initialValue,
    this.projectDeadline,
    this.keepExistingDates = false,
    required this.onSaved,
  });

  final TaskDates? initialValue;
  final DateTime? projectDeadline;
  final bool keepExistingDates;
  final FormFieldSetter<TaskDates> onSaved;

  DateTime? get _existingStart => keepExistingDates && initialValue != null
      ? taskCalendarDate(initialValue!.start)
      : null;
  DateTime? get _existingEnd => keepExistingDates && initialValue != null
      ? taskCalendarDate(initialValue!.end)
      : null;

  bool _isWorkingDate(DateTime day, DateTime today) =>
      !day.isBefore(today) && WorkSchedule.windows(day).isNotEmpty;

  Future<void> _select(FormFieldState<TaskDates> field) async {
    final current = field.value;
    final today = taskCalendarDate(clock.now());
    final existingStart = _existingStart;
    final existingEnd = _existingEnd;
    final firstDate = existingStart != null && existingStart.isBefore(today)
        ? existingStart
        : today;
    final colors = Theme.of(field.context).colorScheme;
    bool allowed(DateTime date) {
      final day = WorkSchedule.date(date);
      return (_isWorkingDate(day, today) ||
              day == existingStart ||
              day == existingEnd) &&
          taskFitsProjectDeadline(taskDateFromCalendar(day), projectDeadline);
    }

    final firstWorkingDay = today.weekday == DateTime.sunday
        ? today.add(const Duration(days: 1))
        : today;
    if (existingStart == null && !allowed(firstWorkingDay)) {
      ScaffoldMessenger.of(field.context).showSnackBar(
        const SnackBar(
          content: Text('Choose a later project deadline to add a task.'),
        ),
      );
      return;
    }
    final selected = [
      if (current != null) ...[
        DateUtils.dateOnly(taskCalendarDate(current.start)),
        if (!current.end.isBefore(current.start))
          DateUtils.dateOnly(taskCalendarDate(current.end)),
      ],
    ];
    final value = selected.every(allowed) ? selected : <DateTime>[];
    final deviceNow = DateTime.now();
    final deviceMonth = DateTime.utc(deviceNow.year, deviceNow.month);
    final result = await showCalendarDatePicker2Dialog(
      context: field.context,
      config: CalendarDatePicker2WithActionButtonsConfig(
        calendarType: CalendarDatePicker2Type.range,
        disableMonthPicker: true,
        firstDate: value.isEmpty && deviceMonth.isBefore(firstDate)
            ? deviceMonth
            : firstDate,
        currentDate: DateUtils.dateOnly(today),
        selectableDayPredicate: allowed,
        selectedDayHighlightColor: colors.primary,
        selectedDayTextStyle: TextStyle(color: colors.onPrimary),
        selectedRangeHighlightColor: colors.primaryContainer,
        selectedRangeDayTextStyle: TextStyle(color: colors.onPrimaryContainer),
      ),
      dialogSize: const Size(325, 400),
      value: value,
      dialogBackgroundColor: colors.surface,
      borderRadius: BorderRadius.circular(15),
      // The range picker uses Flutter Material's theme rather than material_ui's.
      builder: (_, child) => flutter.Theme(
        data: flutter.ThemeData(
          colorScheme: flutter.ColorScheme.fromSeed(
            seedColor: colors.primary,
            brightness: colors.brightness,
            primary: colors.primary,
            onPrimary: colors.onPrimary,
            primaryContainer: colors.primaryContainer,
            onPrimaryContainer: colors.onPrimaryContainer,
            surface: colors.surface,
            onSurface: colors.onSurface,
            onSurfaceVariant: colors.onSurfaceVariant,
            outline: colors.outline,
          ),
        ),
        child: child!,
      ),
    );
    final dates = result?.whereType<DateTime>().toList();
    if (!field.mounted || dates == null || dates.isEmpty) return;
    field.didChange((
      start: taskDateFromCalendar(dates.first),
      end: taskDateFromCalendar(dates.last),
    ));
  }

  String? _validate(TaskDates? dates) {
    if (dates == null || dates.end.isBefore(dates.start)) {
      return 'Select a date or date range';
    }
    final today = taskCalendarDate(clock.now());
    final start = taskCalendarDate(dates.start);
    final end = taskCalendarDate(dates.end);
    if ((!_isWorkingDate(start, today) && start != _existingStart) ||
        (!_isWorkingDate(end, today) && end != _existingEnd)) {
      return 'Choose working dates from today onward';
    }
    if (!taskFitsProjectDeadline(dates.end, projectDeadline)) {
      return 'Choose an end date within the project deadline';
    }
    return null;
  }

  String _format(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final deadline = projectDeadline;
    return FormField<TaskDates>(
      initialValue: initialValue,
      onSaved: onSaved,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: _validate,
      builder: (field) {
        final dates = field.value;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Semantics(
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _select(field),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Time Period',
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  suffixIcon: const Icon(Icons.calendar_today_outlined),
                  errorText: field.errorText,
                  errorMaxLines: 2,
                  helperText: deadline == null
                      ? 'Choose a working day or a date range'
                      : 'Project deadline · ${formatProjectTimestamp(deadline)}',
                  helperMaxLines: 2,
                  border: const OutlineInputBorder(),
                ),
                child: Text(
                  dates == null
                      ? 'Select a date or range'
                      : formatTaskDates(dates.start, dates.end, _format),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
