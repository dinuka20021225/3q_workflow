import 'project_model.dart';
import 'task_model.dart';

enum ProjectStage {
  notStarted('Not Started'),
  ongoing('Ongoing'),
  finished('Finished');

  const ProjectStage(this.label);
  final String label;
}

ProjectStage projectStage(ProjectModel project, List<TaskModel> tasks) {
  if (tasks.isNotEmpty && tasks.every((task) => task.status == 'Completed'))
    return ProjectStage.finished;
  if (project.startedAt != null ||
      tasks.any(
        (task) =>
            task.status != 'Not Started' ||
            task.actualStartDate != null ||
            task.timeTrackingStarted,
      ))
    return ProjectStage.ongoing;
  return ProjectStage.notStarted;
}
