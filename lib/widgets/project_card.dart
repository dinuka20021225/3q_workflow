import '../models/project_priority.dart';
import '../models/project_stage.dart';
import '../models/task_schedule.dart';
import '../models/work_schedule.dart';
import 'helper_function.dart';
import 'project_actions_menu.dart';
import 'project_team.dart';
import 'urgent_project_label.dart';

import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:material_ui/material_ui.dart';

import '../models/project_model.dart';
import '../models/task_model.dart';

class ProjectCard extends StatelessWidget {
  const ProjectCard({
    super.key,
    required this.project,
    required this.tasks,
    required this.isAdmin,
    this.viewerId,
    this.priority,
    this.now,
    this.onDelete,
    this.onTap,
    this.showCompletedDate = false,
    this.createdAt,
  });

  final ProjectModel project;
  final List<TaskModel> tasks;
  final bool isAdmin;
  final String? viewerId;
  final ProjectPriority? priority;
  final DateTime? now;
  final VoidCallback? onDelete;
  final VoidCallback? onTap;
  final bool showCompletedDate;
  final DateTime? createdAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final creatorLabel = projectCreatorLabel(project, viewerId);
    final completed = tasks.where((task) => task.status == 'Completed').length;
    final stage = projectStage(project, tasks);
    final finished = stage == ProjectStage.finished;
    final currentTime = now ?? DateTime.now();
    final deadlines = projectDeadlines(project, tasks);
    final projectAt = deadlines.projectAt;
    final taskAt = deadlines.taskAt;
    final plannedFinish = projectAt == null
        ? plannedFinishForTasks(tasks)
        : null;
    final showTask =
        taskAt != null && (projectAt == null || taskAt.isBefore(projectAt));
    final date = showCompletedDate && finished
        ? project.completedDate
        : createdAt;
    final card = Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: project.isUrgent
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: colors.error.withValues(alpha: 0.55)),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: project.isUrgent
                          ? colors.errorContainer
                          : colors.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        finished
                            ? Icons.check_circle_outline
                            : Icons.folder_outlined,
                        color: project.isUrgent
                            ? colors.onErrorContainer
                            : colors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      project.projectName,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (isAdmin && project.id != null)
                    ProjectActionsMenu(project: project)
                  else if (onTap != null)
                    const Icon(Icons.chevron_right),
                ],
              ),
              if (project.projectDescription.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  project.projectDescription,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    project.review?.pending == true ||
                            project.review?.name == 'changesRequested'
                        ? project.review!.label
                        : stage.label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.primary,
                    ),
                  ),
                  if (project.isUrgent) const UrgentProjectLabel(),
                  if (priority == ProjectPriority.dueSoon)
                    Text(
                      'Due soon',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              if (!finished && (showTask || projectAt != null)) ...[
                const SizedBox(height: 6),
                if (showTask)
                  _deadlineText(context, taskAt, currentTime, isProject: false),
                if (projectAt != null)
                  _deadlineText(
                    context,
                    projectAt,
                    currentTime,
                    isProject: true,
                  ),
              ],
              if (plannedFinish != null)
                Padding(
                  padding: EdgeInsets.only(top: finished || !showTask ? 6 : 0),
                  child: Text(
                    'Planned finish · ${formatProjectTimestamp(plannedFinish)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                tasks.isEmpty
                    ? 'No tasks yet'
                    : '$completed of ${tasks.length} tasks complete',
              ),
              if (tasks.isNotEmpty) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: completed / tasks.length,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(8),
                ),
              ],
              if (creatorLabel != null ||
                  date != null ||
                  tasks.any(
                    (task) => task.assignedUserId?.isNotEmpty == true,
                  )) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: ProjectTeam(tasks: tasks, compact: true)),
                    if (creatorLabel != null || date != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (creatorLabel != null)
                              Text(
                                creatorLabel,
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            if (date != null)
                              Text(
                                '${showCompletedDate && finished ? 'Finished' : 'Created'} ${MaterialLocalizations.of(context).formatShortDate(WorkSchedule.local(date))}',
                                textAlign: TextAlign.end,
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (!isAdmin || onDelete == null) return card;
    return Slidable(
      key: ValueKey(project.id),
      endActionPane: ActionPane(
        extentRatio: 0.35,
        motion: const ScrollMotion(),
        children: [
          SlidableAction(
            onPressed: (_) => onDelete!(),
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
            icon: Icons.delete_outline,
            label: 'Delete',
          ),
        ],
      ),
      child: card,
    );
  }

  Widget _deadlineText(
    BuildContext context,
    DateTime deadline,
    DateTime now, {
    required bool isProject,
  }) {
    final overdue = !now.isBefore(deadline);
    final label = isProject
        ? (overdue ? 'Project overdue' : 'Project due')
        : (overdue ? 'Task overdue' : 'Next task due');
    final theme = Theme.of(context);
    final time = formatProjectTimestamp(
      deadline,
      relativeTo: overdue ? null : now,
    );
    return Text(
      time.startsWith('today') ? '$label $time' : '$label · $time',
      style: theme.textTheme.bodySmall?.copyWith(
        color: overdue ? theme.colorScheme.error : theme.colorScheme.onSurface,
        fontWeight: overdue ? FontWeight.w600 : null,
      ),
    );
  }
}
