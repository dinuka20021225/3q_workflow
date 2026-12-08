import 'project_model.dart';
import 'task_model.dart';
import 'task_schedule.dart';
import 'work_schedule.dart';

enum ProjectPriority { urgent, overdue, dueSoon, normal }

typedef PrioritizedProject = ({
  ProjectModel project,
  ProjectPriority priority,
  DateTime? due,
});

class ProjectDeadlines {
  const ProjectDeadlines({this.projectAt, this.taskAt});

  final DateTime? projectAt;
  final DateTime? taskAt;

  DateTime? get first {
    final project = projectAt;
    final task = taskAt;
    if (project == null) return task;
    return task != null && task.isBefore(project) ? task : project;
  }
}

ProjectDeadlines projectDeadlines(ProjectModel project, List<TaskModel> tasks) {
  DateTime? nextTask;
  for (final task in tasks) {
    if (!task.canWork) continue;
    final due = taskDueAt(task.endDate, project.deadlineAt);
    if (nextTask == null || due.isBefore(nextTask)) nextTask = due;
  }
  return ProjectDeadlines(projectAt: project.deadlineAt, taskAt: nextTask);
}

List<PrioritizedProject> prioritizeProjects(
  Iterable<ProjectModel> projects,
  List<TaskModel> Function(String?) tasksFor, {
  required DateTime now,
}) {
  final today = WorkSchedule.date(WorkSchedule.local(now));
  final dueSoonThrough = WorkSchedule.addWorkingDays(today, 2);

  return projects.map((project) {
    final due = projectDeadlines(project, tasksFor(project.id)).first;
    var priority = ProjectPriority.normal;
    if (project.isUrgent) {
      priority = ProjectPriority.urgent;
    } else if (due != null) {
      final dueDay = WorkSchedule.date(WorkSchedule.local(due));
      if (!now.isBefore(due)) {
        priority = ProjectPriority.overdue;
      } else if (!dueDay.isAfter(dueSoonThrough)) {
        priority = ProjectPriority.dueSoon;
      }
    }
    return (project: project, priority: priority, due: due);
  }).toList()..sort((a, b) {
    final rank = a.priority.index.compareTo(b.priority.index);
    if (rank != 0) return rank;
    if (a.priority != ProjectPriority.normal && a.due != b.due) {
      if (a.due == null) return 1;
      if (b.due == null) return -1;
      return a.due!.compareTo(b.due!);
    }
    final created = b.project.createdAt.compareTo(a.project.createdAt);
    return created == 0
        ? (a.project.id ?? '').compareTo(b.project.id ?? '')
        : created;
  });
}
