import 'task_model.dart';
import 'work_schedule.dart';

DateTime taskCalendarDate(DateTime instant) =>
    WorkSchedule.date(WorkSchedule.local(instant));

DateTime taskDateFromCalendar(DateTime day) =>
    WorkSchedule.date(day).subtract(WorkSchedule.offset);

DateTime taskDueAt(DateTime endDate, DateTime? projectDeadline) {
  final day = taskCalendarDate(endDate);
  if (projectDeadline != null && day == taskCalendarDate(projectDeadline)) {
    return projectDeadline;
  }
  return WorkSchedule.officeClose(day);
}

bool taskFitsProjectDeadline(DateTime endDate, DateTime? projectDeadline) =>
    projectDeadline == null ||
    !taskDueAt(endDate, projectDeadline).isAfter(projectDeadline);

DateTime? plannedFinishForTasks(Iterable<TaskModel> tasks) {
  DateTime? latest;
  for (final task in tasks) {
    final due = taskDueAt(task.endDate, null);
    if (latest == null || due.isAfter(latest)) latest = due;
  }
  return latest;
}

void validateTaskDeadlines(
  Iterable<TaskModel> tasks,
  DateTime? projectDeadline,
) {
  final conflicts = tasks
      .where(
        (task) =>
            !taskFitsProjectDeadline(task.endDate, projectDeadline) ||
            !taskFitsProjectDeadline(task.startDate, projectDeadline),
      )
      .map((task) => task.title.trim().isEmpty ? 'Untitled task' : task.title)
      .join(', ');
  if (conflicts.isNotEmpty) {
    throw StateError(
      'Move these tasks within the project deadline: $conflicts',
    );
  }
}
