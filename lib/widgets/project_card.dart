import '../models/project_stage.dart';
import 'project_team.dart';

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
    this.onDelete,
    this.onTap,
    this.showCompletedDate = false,
    this.createdAt,
  });

  final ProjectModel project;
  final List<TaskModel> tasks;
  final bool isAdmin;
  final VoidCallback? onDelete;
  final VoidCallback? onTap;
  final bool showCompletedDate;
  final DateTime? createdAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final completed = tasks.where((task) => task.status == 'Completed').length;
    final finished = tasks.isNotEmpty && completed == tasks.length;
    final date = showCompletedDate && finished
        ? project.completedDate
        : createdAt;
    final card = Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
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
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        finished
                            ? Icons.check_circle_outline
                            : Icons.folder_outlined,
                        color: colors.primary,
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
                  if (isAdmin && onDelete != null)
                    PopupMenuButton<String>(
                      tooltip: 'Project actions',
                      onSelected: (_) => onDelete!(),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete project'),
                        ),
                      ],
                    )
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
              Text(
                projectStage(project, tasks).label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.primary,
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
              if (project.createdByName.trim().isNotEmpty ||
                  date != null ||
                  tasks.any(
                    (task) => task.assignedUserId?.isNotEmpty == true,
                  )) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: ProjectTeam(tasks: tasks, compact: true)),
                    if (project.createdByName.trim().isNotEmpty ||
                        date != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (project.createdByName.trim().isNotEmpty)
                              Text(
                                'Created by ${project.createdByName.trim()}',
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            if (date != null)
                              Text(
                                '${showCompletedDate && finished ? 'Finished' : 'Created'} ${MaterialLocalizations.of(context).formatShortDate(date)}',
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
}
