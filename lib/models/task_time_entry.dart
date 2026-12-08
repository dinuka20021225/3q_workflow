import 'date_value.dart';
import 'work_schedule.dart';

class TaskTimeEntry {
  const TaskTimeEntry({
    required this.id,
    required this.projectId,
    required this.taskId,
    required this.employeeId,
    required this.departmentId,
    required this.startedAt,
    this.endedAt,
  });
  final String id, projectId, taskId, employeeId, departmentId;
  final DateTime? startedAt;
  final DateTime? endedAt;

  factory TaskTimeEntry.fromMap(String id, Map<String, dynamic> data) =>
      TaskTimeEntry(
        id: id,
        projectId: data['projectId'] as String,
        taskId: data['taskId'] as String,
        employeeId: data['employeeId'] as String,
        departmentId: data['departmentId'] as String,
        startedAt: dateValue(data['startedAt']),
        endedAt: dateValue(data['endedAt']),
      );

  Duration workingTime({DateTime? day, required DateTime now}) =>
      startedAt == null
      ? Duration.zero
      : WorkSchedule.between(startedAt!, endedAt ?? now, day: day);

  static Duration totalWorkingTime(
    Iterable<TaskTimeEntry> entries, {
    DateTime? day,
    required DateTime now,
  }) => entries.fold(
    Duration.zero,
    (total, entry) => total + entry.workingTime(day: day, now: now),
  );
}
