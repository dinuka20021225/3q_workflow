import 'project_model.dart';
import 'project_stage.dart';
import 'task_completion.dart';
import 'task_model.dart';
import 'task_schedule.dart';
import 'task_time_entry.dart';
import 'work_review.dart';
import 'work_schedule.dart';

class DailyProjectProgress {
  int total = 0;
  int finished = 0;

  void add({required bool finishedThatDay}) {
    total++;
    if (finishedThatDay) finished++;
  }
}

class DayTotals {
  int due = 0;
  int doneDue = 0;
  int completed = 0;
  int overdue = 0;
  Duration tracked = Duration.zero;

  bool get hasActivity => completed > 0 || tracked > Duration.zero;

  void add(DayTotals other) {
    due += other.due;
    doneDue += other.doneDue;
    completed += other.completed;
    overdue += other.overdue;
    tracked += other.tracked;
  }
}

class DailyTeamReport {
  DailyTeamReport({
    required Iterable<ProjectModel> projects,
    required List<TaskModel> Function(String?) tasksFor,
    required Iterable<TaskTimeEntry> entries,
    required Iterable<TaskCompletion> history,
    required DateTime day,
    required DateTime now,
    String? ownerId,
  }) {
    final selected = WorkSchedule.date(day);
    final today = WorkSchedule.date(WorkSchedule.local(now));
    final dayStart = WorkSchedule.atMinute(selected, 0);
    final dayEnd = WorkSchedule.atMinute(selected, 24 * 60);
    final asOf = selected == today ? now : dayEnd;
    final completions = completionsOnDay(
      projects: projects,
      tasksFor: tasksFor,
      history: history,
      day: selected,
    );
    final historicalCompletions = {
      if (selected != today)
        for (final record in history)
          if (record.completedAt?.isBefore(dayEnd) == true) record.key,
    };

    for (final project in projects) {
      final departmentId = project.departmentId;
      final projectId = project.id;
      if (departmentId == null || projectId == null) continue;
      final tasks = tasksFor(projectId);
      if (project.createdAt.isBefore(dayEnd)) {
        final isFinished =
            projectStage(project, tasks) == ProjectStage.finished;
        final finishedAt =
            project.completedDate ??
            (project.review == ReviewState.approved
                ? null
                : calculateProjectCompletionDate(tasks));
        // A finished project with no usable date cannot be placed on the calendar.
        if (!isFinished ||
            (finishedAt != null && !finishedAt.isBefore(dayStart))) {
          final finishedThatDay = isFinished && finishedAt!.isBefore(dayEnd);
          projectsTotal.add(finishedThatDay: finishedThatDay);
          _projectsByDepartment
              .putIfAbsent(departmentId, DailyProjectProgress.new)
              .add(finishedThatDay: finishedThatDay);
        }
      }
      for (final task in tasks) {
        final taskId = task.id;
        if (taskId == null) continue;
        final due = taskDueAt(task.endDate, project.deadlineAt);
        final isDue = WorkSchedule.date(WorkSchedule.local(due)) == selected;
        final finished = selected == today
            ? task.status == 'Completed'
            : task.actualEndDate?.isBefore(dayEnd) == true ||
                  historicalCompletions.contains((projectId, taskId));
        final isOverdue =
            !(selected == today && task.review?.pending == true) &&
            !finished &&
            !asOf.isBefore(due) &&
            WorkSchedule.date(WorkSchedule.local(due)).compareTo(selected) <= 0;
        if (!isDue && !isOverdue) continue;
        // Credit the employee whose completion is being reported on this date.
        final employeeId =
            isDue && finished && completions.containsKey((projectId, taskId))
            ? completions[(projectId, taskId)]!.employeeId
            : task.assignedUserId;
        for (final totals in _targets(departmentId, employeeId)) {
          if (isDue) {
            totals.due++;
            if (finished) totals.doneDue++;
          }
          if (isOverdue) totals.overdue++;
        }
      }
    }
    for (final record in completions.values) {
      for (final totals in _targets(record.departmentId, record.employeeId)) {
        totals.completed++;
      }
    }
    for (final entry in entries) {
      if (entry.employeeId == ownerId) continue;
      final duration = entry.workingTime(day: selected, now: now);
      if (duration == Duration.zero) continue;
      for (final totals in _targets(entry.departmentId, entry.employeeId)) {
        totals.tracked += duration;
      }
    }
  }

  final _departments = <String, DayTotals>{};
  final _members = <String, Map<String, DayTotals>>{};
  final _projectsByDepartment = <String, DailyProjectProgress>{};
  final projectsTotal = DailyProjectProgress();

  Iterable<DayTotals> _targets(String departmentId, String? employeeId) sync* {
    yield _departments.putIfAbsent(departmentId, DayTotals.new);
    if (employeeId != null) {
      yield _members
          .putIfAbsent(departmentId, () => {})
          .putIfAbsent(employeeId, DayTotals.new);
    }
  }

  DayTotals department(String id) => _departments[id] ?? DayTotals();
  DailyProjectProgress projectsForDepartment(String id) =>
      _projectsByDepartment[id] ?? DailyProjectProgress();
  Map<String, DayTotals> members(String id) => _members[id] ?? const {};
}
