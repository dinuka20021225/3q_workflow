import 'package:_3q_workflow/models/project_model.dart';
import 'package:intl/intl.dart';

import '../models/work_schedule.dart';

export '../models/project_stage.dart' show calculateProjectCompletionDate;

String formatProjectTimestamp(DateTime instant, {DateTime? relativeTo}) {
  final local = WorkSchedule.local(instant);
  final today = relativeTo == null
      ? null
      : WorkSchedule.date(WorkSchedule.local(relativeTo));
  final date = today == WorkSchedule.date(local)
      ? 'today'
      : DateFormat('MMM d, y').format(local);
  return "$date · ${DateFormat('h:mm a').format(local)}";
}

String? projectCreatorLabel(ProjectModel project, String? viewerId) {
  if (viewerId != null &&
      viewerId.isNotEmpty &&
      viewerId == project.createdById) {
    return 'Created by you';
  }
  final name = project.createdByName.trim();
  return name.isEmpty ? null : 'Created by $name';
}
