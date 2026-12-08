import '../../../services/task_time_service.dart';
import '../../../widgets/tracked_work_time.dart';
import '../../../models/project_stage.dart';
import '../../../models/task_schedule.dart';
import '../../../widgets/project_team.dart';

import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/widgets/helper_function.dart';
import 'package:_3q_workflow/widgets/project_actions_menu.dart';
import 'package:_3q_workflow/widgets/task_date_field.dart';
import 'package:_3q_workflow/widgets/urgent_project_label.dart';
import 'package:_3q_workflow/widgets/user_avatar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../widgets/loading_status.dart';

import '../../../widgets/work_review_panel.dart';

class ProjectDetailPage extends StatefulWidget {
  const ProjectDetailPage({
    super.key,
    required this.projectId,
    this.focusTaskId,
  });

  final String projectId;
  final String? focusTaskId;

  @override
  State<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends State<ProjectDetailPage> {
  late final TaskService _taskService = TaskService();
  final DateFormat _dateFormat = DateFormat('MMM dd, yyyy');
  String? _openedTaskId;

  @override
  void didUpdateWidget(ProjectDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.projectId != oldWidget.projectId ||
        widget.focusTaskId != oldWidget.focusTaskId) {
      _openedTaskId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<HomeDataProvider>();
    final project = data.projects
        .where((project) => project.id == widget.projectId)
        .firstOrNull;
    final tasks = data.tasksFor(widget.projectId);
    final error = data.accessError ?? data.projectsError;
    final focusTask = widget.focusTaskId;
    if (project != null &&
        error == null &&
        !data.projectsLoading &&
        focusTask != null &&
        _openedTaskId != focusTask) {
      final task = tasks.where((task) => task.id == focusTask).firstOrNull;
      if (task != null) {
        _openedTaskId = focusTask;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              widget.focusTaskId == focusTask &&
              ModalRoute.isCurrentOf(context) == true) {
            _showTaskDialog(task);
          }
        });
      }
    }

    return Scaffold(
      appBar: AppBar(
        leading: context.canPop()
            ? null
            : BackButton(onPressed: () => context.go('/projects')),
        actions: [
          if (error == null && project != null && data.canEditProject(project))
            ProjectActionsMenu(
              project: project,
              onDeleted: () {
                if (!context.mounted) return;
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/projects');
                }
              },
            ),
        ],
      ),
      body: error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Unable to load project: $error'),
                  TextButton(onPressed: data.retry, child: const Text('Retry')),
                ],
              ),
            )
          : data.projectsLoading
          ? const LoadingStatus('Loading project…')
          : project == null
          ? const Center(child: Text('This project could not be found.'))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Project Header Section
                  _buildProjectHeader(project, tasks, data.userId),
                  WorkReviewPanel(key: ValueKey(project.id), project: project),
                  const SizedBox(height: 24),

                  if (project.projectDescription.trim().isNotEmpty) ...[
                    Text('Description', style: AppTextStyle.headline3),
                    const SizedBox(height: 5),
                    Text(
                      project.projectDescription,
                      style: AppTextStyle.bodyText2,
                    ),
                    const SizedBox(height: 24),
                  ],

                  // Project Timeline
                  _buildProjectTimeline(project, tasks),
                  const SizedBox(height: 24),

                  Text('Assigned team', style: AppTextStyle.headline3),
                  const SizedBox(height: 8),
                  ProjectTeam(tasks: tasks),
                  const SizedBox(height: 24),

                  // Tasks Section
                  Text('Tasks', style: AppTextStyle.headline3),
                  const SizedBox(height: 8),
                  _buildTasksList(data, tasks, project.deadlineAt),
                ],
              ),
            ),
    );
  }

  Widget _buildProjectHeader(
    ProjectModel project,
    List<TaskModel> tasks,
    String? viewerId,
  ) {
    final completed = tasks.where((task) => task.status == 'Completed').length;
    final creatorLabel = projectCreatorLabel(project, viewerId);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(project.projectName, style: AppTextStyle.headline2),

            if (creatorLabel != null) ...[
              const SizedBox(height: 4),
              Text(creatorLabel, style: AppTextStyle.bodyText2),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  project.review?.pending == true
                      ? project.review!.label
                      : projectStage(project, tasks).label,
                ),
                if (project.isUrgent) const UrgentProjectLabel(),
              ],
            ),
            Text('$completed of ${tasks.length} tasks complete'),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: tasks.isEmpty ? 0 : completed / tasks.length,
              minHeight: 6,
              borderRadius: BorderRadius.circular(8),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProjectTimeline(ProjectModel project, List<TaskModel> tasks) {
    final colors = Theme.of(context).colorScheme;
    final finish = project.deadlineAt ?? plannedFinishForTasks(tasks);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Project Timeline', style: AppTextStyle.headline3),
        const SizedBox(height: 8),
        Wrap(
          spacing: 24,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Created',
                  style: AppTextStyle.bodyText1.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                Text(
                  formatProjectTimestamp(project.createdAt),
                  style: AppTextStyle.bodyText2,
                ),
              ],
            ),
            if (finish != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project.deadlineAt == null
                        ? 'Planned finish'
                        : 'Project Deadline',
                    style: AppTextStyle.bodyText1.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    formatProjectTimestamp(finish),
                    style: AppTextStyle.bodyText2,
                  ),
                ],
              ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Last Updated',
                  style: AppTextStyle.bodyText1.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                Text(
                  _dateFormat.format(project.updatedAt),
                  style: AppTextStyle.bodyText2,
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTasksList(
    HomeDataProvider data,
    List<TaskModel> tasks,
    DateTime? projectDeadline,
  ) {
    final colors = Theme.of(context).colorScheme;
    if (tasks.isEmpty) {
      return Column(
        children: [
          const SizedBox(height: 20),
          Icon(Icons.task, size: 60, color: colors.outline),
          const SizedBox(height: 10),
          Text('No tasks yet', style: AppTextStyle.bodyText1),
          const SizedBox(height: 5),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: tasks.map((task) {
        final assignee = data.userById(task.assignedUserId);
        final assigneeName = assignee?.name ?? task.assignedUserName;
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _showTaskDialog(task),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Task title and status
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        task.title,
                        style: AppTextStyle.headline3.copyWith(
                          decoration: task.status == 'Completed'
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      Chip(
                        label: Text(
                          task.visibleStatus,
                          style: AppTextStyle.bodyText2.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        backgroundColor: _getStatusColor(task.status),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Task dates
                  Text(
                    formatTaskDates(
                      task.startDate,
                      task.endDate,
                      _dateFormat.format,
                    ),
                    style: AppTextStyle.bodyText2,
                  ),
                  if (projectDeadline != null && task.canWork)
                    Text(
                      'Due · ${formatProjectTimestamp(taskDueAt(task.endDate, projectDeadline))}',
                      style: AppTextStyle.bodyText2,
                    ),

                  TrackedWorkTime.task(
                    projectId: widget.projectId,
                    taskId: task.id!,
                    trackingStarted: task.timeTrackingStarted,
                  ),
                  const SizedBox(height: 8),
                  // Assigned user (if available)
                  if (assigneeName != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        UserAvatar(
                          userId: task.assignedUserId,
                          name: assigneeName,
                          firstName: assignee?.firstName,
                          lastName: assignee?.lastName,
                          radius: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Assigned to: $assigneeName',
                            style: AppTextStyle.bodyText2.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Completed':
        return const Color(0xFF257449);
      case 'Ongoing':
        return const Color(0xFF8B540E);
      default:
        return const Color(0xFF505D6C);
    }
  }

  void _showTaskDialog(TaskModel task) {
    String? pendingMessage;
    String? actionError;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => Consumer<HomeDataProvider>(
          builder: (context, session, _) {
            final project = session.projects
                .where((item) => item.id == widget.projectId)
                .firstOrNull;
            final current =
                session
                    .tasksFor(widget.projectId)
                    .where((item) => item.id == task.id)
                    .firstOrNull ??
                task;
            final canUpdate =
                project != null && session.canUpdateTask(project, current);
            final canTrack =
                canUpdate &&
                current.assignedUserId == session.userId &&
                session.workspace != null;
            final running = current.activeSessionId != null;
            Future<void> run(
              String message,
              Future<void> Function() action,
            ) async {
              if (pendingMessage != null) return;
              setDialogState(() {
                pendingMessage = message;
                actionError = null;
              });
              try {
                await action();
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              } catch (error) {
                if (dialogContext.mounted) {
                  setDialogState(() {
                    pendingMessage = null;
                    actionError = error is StateError
                        ? error.message.toString()
                        : 'Could not update the task. Try again.';
                  });
                }
              }
            }

            Future<void> updateStatus(String status) =>
                _taskService.updateTaskStatus(
                  projectId: widget.projectId,
                  taskId: current.id!,
                  status: status,
                  updateProject: session.canManageProject(project!),
                );

            return PopScope(
              canPop: pendingMessage == null,
              child: AlertDialog(
                scrollable: true,
                title: Text(current.title),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Planned: ${formatTaskDates(current.startDate, current.endDate, _dateFormat.format)}',
                    ),
                    if (current.canWork)
                      Text(
                        'Due · ${formatProjectTimestamp(taskDueAt(current.endDate, project?.deadlineAt))}',
                      ),
                    if (current.assignedUserName != null)
                      Text('Assigned to: ${current.assignedUserName}'),
                    const SizedBox(height: 12),
                    TrackedWorkTime.task(
                      projectId: widget.projectId,
                      taskId: current.id!,
                      trackingStarted: current.timeTrackingStarted,
                    ),
                    if (current.actualStartDate != null)
                      Text(
                        'First started: ${DateFormat('MMM d, h:mm a').format(current.actualStartDate!.toUtc().add(const Duration(hours: 5, minutes: 30)))}',
                      ),
                    const SizedBox(height: 16),
                    if (actionError case final error?)
                      Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (pendingMessage case final message?)
                      LoadingStatus(message, compact: true)
                    else if (current.status == 'Completed') ...[
                      const Text('Task completed'),
                      if (canUpdate)
                        OutlinedButton.icon(
                          onPressed: () => run(
                            'Reopening task…',
                            () => updateStatus('Ongoing'),
                          ),
                          icon: const Icon(Icons.replay),
                          label: const Text('Reopen Task'),
                        ),
                    ] else if (canUpdate) ...[
                      if (canTrack)
                        FilledButton.icon(
                          onPressed: () => run(
                            running
                                ? 'Pausing timer…'
                                : current.timeTrackingStarted
                                ? 'Resuming task…'
                                : 'Starting task…',
                            () {
                              final time = TaskTimeService(
                                session.workspace!.db,
                              );
                              return running
                                  ? time.pause(widget.projectId, current.id!)
                                  : time.start(
                                      widget.projectId,
                                      current.id!,
                                      session.userId!,
                                    );
                            },
                          ),
                          icon: Icon(running ? Icons.pause : Icons.play_arrow),
                          label: Text(
                            running
                                ? 'Pause Task'
                                : current.timeTrackingStarted
                                ? 'Resume Task'
                                : 'Start Task',
                          ),
                        ),
                      if (!canTrack && current.status == 'Not Started')
                        const Text(
                          'The assigned employee can start this task and track working time.',
                        ),
                    ],
                    if (project != null)
                      WorkReviewPanel(
                        key: ValueKey(current.id),
                        project: project,
                        task: current,
                        disabled: pendingMessage != null,
                      ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: pendingMessage == null
                        ? () => Navigator.pop(dialogContext)
                        : null,
                    child: const Text('Close'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
