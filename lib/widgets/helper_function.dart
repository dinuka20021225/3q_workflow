import 'package:_3q_workflow/models/task_model.dart';

DateTime? calculateProjectCompletionDate(List<TaskModel> tasks) {
  if (tasks.isEmpty || tasks.any((task) => task.status != 'Completed'))
    return null;
  final completedTasks = tasks
      .where((task) => task.status == 'Completed' && task.actualEndDate != null)
      .toList();

  if (completedTasks.isEmpty) return null;

  completedTasks.sort((a, b) => b.actualEndDate!.compareTo(a.actualEndDate!));
  return completedTasks.first.actualEndDate;
}
