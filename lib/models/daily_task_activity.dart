import 'project_model.dart';
import 'task_completion.dart';
import 'task_model.dart';
import 'task_schedule.dart';
import 'task_time_entry.dart';
import 'work_review.dart';
import 'work_schedule.dart';

class DailyTaskActivity {
  const DailyTaskActivity({
    required this.projectId,
    required this.taskId,
    required this.projectName,
    required this.entries,
    this.task,
    this.dueAt,
    this.recordedTitle,
    required this.completedToday,
    this.review,
  });
  final String projectId, taskId, projectName;
  final TaskModel? task;
  final DateTime? dueAt;
  final String? recordedTitle;
  final List<TaskTimeEntry> entries;
  final bool completedToday;
  final EmployeeTaskReview? review;
  bool get running => entries.any((entry) => entry.endedAt == null);
  bool get hasActivity =>
      entries.isNotEmpty || completedToday || review?.hasActivityOnDay == true;
  String get title =>
      recordedTitle ?? task?.title ?? 'Removed or unavailable task';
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
  Iterable<TaskCompletion> history = const [],
  Map<(String, String), EmployeeTaskReview> reviews = const {},
}) {
  final start = WorkSchedule.date(day).subtract(WorkSchedule.offset);
  final end = start.add(const Duration(days: 1));
  final sessions = <(String, String), List<TaskTimeEntry>>{};
  final completions =
      completionsOnDay(
        projects: projects,
        tasksFor: tasksFor,
        history: history,
        day: day,
      )..removeWhere(
        (_, event) =>
            event.employeeId != userId ||
            (departmentId != null && event.departmentId != departmentId),
      );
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
      final completion = completions.remove((project.id!, task.id!));
      final completed = completion != null;
      final review = reviews[(project.id!, task.id!)];
      if (records.isEmpty &&
          !completed &&
          review?.hasActivityOnDay != true &&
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
          dueAt: taskDueAt(task.endDate, project.deadlineAt),
          recordedTitle: completion?.title,
          entries: records,
          completedToday: completed,
          review: review,
        ),
      );
    }
  }
  for (final item in sessions.entries) {
    final completion = completions.remove(item.key);
    result.add(
      DailyTaskActivity(
        projectId: item.key.$1,
        taskId: item.key.$2,
        projectName: 'Previous project',
        entries: item.value,
        completedToday: completion != null,
        recordedTitle: completion?.title,
      ),
    );
  }
  for (final completion in completions.values) {
    result.add(
      DailyTaskActivity(
        projectId: completion.projectId,
        taskId: completion.taskId,
        projectName: 'Previous project',
        entries: const [],
        completedToday: true,
        recordedTitle: completion.title,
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
