import 'date_value.dart';
import 'project_model.dart';
import 'task_model.dart';
import 'work_schedule.dart';

typedef TaskKey = (String, String);

class TaskCompletion {
  const TaskCompletion({
    required this.projectId,
    required this.taskId,
    required this.departmentId,
    required this.employeeId,
    required this.title,
    required this.completedAt,
  });

  final String projectId, taskId, departmentId, title;
  final String? employeeId;
  final DateTime? completedAt;
  TaskKey get key => (projectId, taskId);

  factory TaskCompletion.fromMap(Map<String, dynamic> data) => TaskCompletion(
    projectId: data['projectId'] as String,
    taskId: data['taskId'] as String,
    departmentId: data['departmentId'] as String,
    employeeId: data['employeeId'] as String?,
    title: data['title'] as String,
    completedAt: dateValue(data['completedAt']),
  );
}

Map<TaskKey, TaskCompletion> completionsOnDay({
  required Iterable<ProjectModel> projects,
  required List<TaskModel> Function(String?) tasksFor,
  required Iterable<TaskCompletion> history,
  required DateTime day,
}) {
  final date = WorkSchedule.date(day);
  bool isOnDay(DateTime? instant) =>
      instant != null && WorkSchedule.date(WorkSchedule.local(instant)) == date;
  final completed = <TaskKey, TaskCompletion>{};
  for (final record in history) {
    if (!isOnDay(record.completedAt)) continue;
    final previous = completed[record.key]?.completedAt;
    if (previous == null || record.completedAt!.isAfter(previous)) {
      completed[record.key] = record;
    }
  }
  // Older app versions only recorded the completion on the task itself.
  for (final project in projects) {
    final projectId = project.id;
    if (projectId == null) continue;
    for (final task in tasksFor(projectId)) {
      final taskId = task.id;
      if (taskId == null ||
          task.status != 'Completed' ||
          !isOnDay(task.actualEndDate))
        continue;
      completed.putIfAbsent(
        (projectId, taskId),
        () => TaskCompletion(
          projectId: projectId,
          taskId: taskId,
          departmentId: project.departmentId ?? '',
          employeeId: task.assignedUserId,
          title: task.title,
          completedAt: task.actualEndDate,
        ),
      );
    }
  }
  return completed;
}
