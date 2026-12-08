import 'project_model.dart';
import 'task_model.dart';
import 'work_review.dart';

enum ProjectStage {
  notStarted('Not Started'),
  ongoing('Ongoing'),
  finished('Finished');

  const ProjectStage(this.label);
  final String label;
}

ProjectStage projectStage(ProjectModel project, List<TaskModel> tasks) {
  if (project.review == ReviewState.approved) return ProjectStage.finished;
  final requiresApproval =
      project.reviewRequired ||
      project.review != null ||
      tasks.any((task) => task.review != null);
  if (!requiresApproval &&
      ((tasks.isEmpty && project.isCompleted) ||
          (tasks.isNotEmpty &&
              tasks.every((task) => task.status == 'Completed')))) {
    return ProjectStage.finished;
  }
  if (project.review != null ||
      project.startedAt != null ||
      tasks.any(taskHasStarted))
    return ProjectStage.ongoing;
  return ProjectStage.notStarted;
}

bool taskHasStarted(TaskModel task) =>
    task.status != 'Not Started' ||
    task.actualStartDate != null ||
    task.timeTrackingStarted ||
    task.activeSessionId != null;

DateTime? calculateProjectCompletionDate(List<TaskModel> tasks) {
  if (tasks.any((task) => task.status != 'Completed')) return null;
  DateTime? latest;
  for (final task in tasks) {
    final completed = task.actualEndDate;
    if (completed != null && (latest == null || completed.isAfter(latest))) {
      latest = completed;
    }
  }
  return latest;
}
