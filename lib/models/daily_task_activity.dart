import 'project_model.dart';
import 'task_model.dart';
import 'task_time_entry.dart';
import 'work_schedule.dart';

class DailyTaskActivity {
  const DailyTaskActivity({
    required this.projectId,
    required this.taskId,
    required this.projectName,
    required this.entries,
    this.task,
    required this.completedToday,
  });
  final String projectId, taskId, projectName;
  final TaskModel? task;
  final List<TaskTimeEntry> entries;
  final bool completedToday;
  bool get running => entries.any((entry) => entry.endedAt == null);
  bool get hasActivity => entries.isNotEmpty || completedToday;
  String get title => task?.title ?? 'Removed or unavailable task';
  Duration time(DateTime day, DateTime now) => entries.fold(
    Duration.zero,
    (sum, entry) => sum + entry.workingTime(day: day, now: now),
  );
}

/// Uses task identities and persisted sessions, never the old manual checklist.
List<DailyTaskActivity> dailyTaskActivities({
  required Iterable<ProjectModel> projects,
  required List<TaskModel> Function(String?) tasksFor,
  required Iterable<TaskTimeEntry> entries,
  required String userId,
  required DateTime day,
  required DateTime now,
  String? departmentId,
  bool includeAvailable = false,
}) {
  final start = WorkSchedule.date(day).subtract(WorkSchedule.offset);
  final end = start.add(const Duration(days: 1));
  final sessions = <(String, String), List<TaskTimeEntry>>{};
  for (final entry in entries) {
    final began = entry.startedAt;
    final ended = entry.endedAt ?? now;
    if (entry.employeeId != userId ||
        (departmentId != null && entry.departmentId != departmentId) ||
        began == null ||
        !began.isBefore(end) ||
        ended.isBefore(start) ||
        (ended == start && began.isBefore(start)))
      continue;
    (sessions[(entry.projectId, entry.taskId)] ??= []).add(entry);
  }
  final result = <DailyTaskActivity>[];
  for (final project in projects) {
    if (project.id == null ||
        (departmentId != null && project.departmentId != departmentId))
      continue;
    for (final task in tasksFor(project.id)) {
      if (task.id == null) continue;
      final records = sessions.remove((project.id!, task.id!)) ?? [];
      final completed =
          task.assignedUserId == userId &&
          task.status == 'Completed' &&
          task.actualEndDate != null &&
          WorkSchedule.date(WorkSchedule.local(task.actualEndDate!)) ==
              WorkSchedule.date(day);
      if (records.isEmpty &&
          !completed &&
          !(includeAvailable &&
              task.assignedUserId == userId &&
              task.status != 'Completed'))
        continue;
      result.add(
        DailyTaskActivity(
          projectId: project.id!,
          taskId: task.id!,
          projectName: project.projectName,
          task: task,
          entries: records,
          completedToday: completed,
        ),
      );
    }
  }
  for (final item in sessions.entries) {
    result.add(
      DailyTaskActivity(
        projectId: item.key.$1,
        taskId: item.key.$2,
        projectName: 'Previous project',
        entries: item.value,
        completedToday: false,
      ),
    );
  }
  result.sort((a, b) {
    final aRank = a.running
        ? 0
        : a.hasActivity
        ? 1
        : 2;
    final bRank = b.running
        ? 0
        : b.hasActivity
        ? 1
        : 2;
    return aRank != bRank ? aRank.compareTo(bRank) : a.title.compareTo(b.title);
  });
  return result;
}
