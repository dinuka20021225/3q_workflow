import 'project_model.dart';
import 'project_stage.dart';
import 'task_model.dart';
import 'task_schedule.dart';
import 'work_schedule.dart';

enum PersonalWorkPriority {
  overdue('Overdue'),
  dueToday('Due today'),
  dueSoon('Due soon'),
  upcoming('Upcoming');

  const PersonalWorkPriority(this.label);
  final String label;
}

typedef PersonalProjectWork = ({
  ProjectModel project,
  TaskModel task,
  DateTime due,
  PersonalWorkPriority priority,
  int completed,
  int taskCount,
});

typedef PersonalWorkCounts = ({int overdue, int dueToday, int upcoming});

({
  PersonalProjectWork? running,
  List<PersonalProjectWork> projects,
  PersonalWorkCounts counts,
})
personalProjectWork({
  required Iterable<ProjectModel> projects,
  required List<TaskModel> Function(String?) tasksFor,
  required String userId,
  required DateTime now,
}) {
  final today = taskCalendarDate(now);
  final dueSoonThrough = WorkSchedule.addWorkingDays(today, 2);
  PersonalWorkPriority urgency(DateTime deadline) {
    final day = taskCalendarDate(deadline);
    if (!now.isBefore(deadline)) return PersonalWorkPriority.overdue;
    if (day == today) return PersonalWorkPriority.dueToday;
    if (!day.isAfter(dueSoonThrough)) return PersonalWorkPriority.dueSoon;
    return PersonalWorkPriority.upcoming;
  }

  final upcoming = <PersonalProjectWork>[];
  PersonalProjectWork? running;
  var overdueCount = 0;
  var dueTodayCount = 0;
  var upcomingCount = 0;
  for (final project in projects) {
    if (project.id == null) continue;
    final tasks = tasksFor(project.id);
    if (projectStage(project, tasks) != ProjectStage.ongoing) continue;
    final mine = tasks.where((task) => task.assignedUserId == userId).toList();
    final completed = mine.where((task) => task.status == 'Completed').length;
    PersonalProjectWork? next;
    for (final task in mine) {
      if (task.id == null || !task.canWork) continue;
      final due = taskDueAt(task.endDate, project.deadlineAt);
      final item = (
        project: project,
        task: task,
        due: due,
        priority: urgency(due),
        completed: completed,
        taskCount: mine.length,
      );
      if (task.activeSessionId != null && task.activeTimerUserId == userId) {
        if (running == null || _compareWork(item, running) < 0) running = item;
        continue;
      }
      switch (item.priority) {
        case PersonalWorkPriority.overdue:
          overdueCount++;
        case PersonalWorkPriority.dueToday:
          dueTodayCount++;
        case PersonalWorkPriority.dueSoon:
        case PersonalWorkPriority.upcoming:
          upcomingCount++;
      }
      if (next == null || _compareWork(item, next) < 0) next = item;
    }
    if (next != null) upcoming.add(next);
  }
  return (
    running: running,
    projects: upcoming..sort(_compareWork),
    counts: (
      overdue: overdueCount,
      dueToday: dueTodayCount,
      upcoming: upcomingCount,
    ),
  );
}

int _compareWork(PersonalProjectWork a, PersonalProjectWork b) {
  final priority = a.priority.index.compareTo(b.priority.index);
  if (priority != 0) return priority;
  if (a.project.isUrgent != b.project.isUrgent)
    return a.project.isUrgent ? -1 : 1;
  final due = a.due.compareTo(b.due);
  if (due != 0) return due;
  final project = a.project.id!.compareTo(b.project.id!);
  return project != 0 ? project : a.task.id!.compareTo(b.task.id!);
}
