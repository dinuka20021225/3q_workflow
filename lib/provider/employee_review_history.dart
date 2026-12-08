import 'package:flutter/foundation.dart' show setEquals;

import '../models/work_review.dart';
import '../models/work_schedule.dart';
import '../services/work_review_service.dart';
import 'home_data_provider.dart';

class EmployeeReviewHistory {
  (DateTime, String?, String, String?)? _scope;
  Set<(String, String, String?)>? _versions;
  Future<Map<(String, String), EmployeeTaskReview>>? _reviews;

  void invalidate() => _versions = null;

  Future<Map<(String, String), EmployeeTaskReview>> load(
    HomeDataProvider session, {
    required String employeeId,
    required DateTime day,
    String? departmentId,
  }) {
    final dayStart = WorkSchedule.atMinute(day, 0);
    final dayEnd = WorkSchedule.atMinute(day, 24 * 60);
    final workedOn = {
      for (final entry in session.timeEntries)
        if (entry.employeeId == employeeId) (entry.projectId, entry.taskId),
      for (final event in session.taskCompletions)
        if (event.employeeId == employeeId) event.key,
    };
    final versions = {
      for (final project in session.projects)
        if (project.id != null &&
            project.createdAt.isBefore(dayEnd) &&
            (departmentId == null || project.departmentId == departmentId))
          for (final task in session.tasksFor(project.id))
            if (task.id != null &&
                task.review != null &&
                (task.assignedUserId == employeeId ||
                    workedOn.contains((project.id!, task.id!))) &&
                (session.canManageProject(project) ||
                    task.assignedUserId == session.userId))
              (project.id!, task.id!, task.reviewEventId),
    };
    final scope = (day, session.userId, employeeId, departmentId);
    if (_scope != scope || !setEquals(_versions, versions)) {
      _scope = scope;
      _versions = versions;
      _reviews = WorkReviewService(session.workspace!.db).employeeTaskReviews(
        tasks: versions.map((entry) => (entry.$1, entry.$2)),
        employeeId: employeeId,
        start: dayStart,
        end: dayEnd,
      );
    }
    return _reviews!;
  }
}
