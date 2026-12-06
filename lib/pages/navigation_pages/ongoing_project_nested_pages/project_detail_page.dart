import '../../../services/task_time_service.dart';
import '../../../widgets/tracked_work_time.dart';
import '../../../models/project_stage.dart';
import '../../../widgets/project_team.dart';

import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/widgets/user_avatar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class ProjectDetailPage extends StatefulWidget {
  const ProjectDetailPage({super.key, required this.projectId});

  final String projectId;

  @override
  State<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends State<ProjectDetailPage> {
  late final TaskService _taskService = TaskService();
  final DateFormat _dateFormat = DateFormat('MMM dd, yyyy');

  @override
  Widget build(BuildContext context) {
    final data = context.watch<HomeDataProvider>();
    final project = data.projects
        .where((project) => project.id == widget.projectId)
        .firstOrNull;
    final tasks = data.tasksFor(widget.projectId);
    final error = data.projectsError;

    return Scaffold(
      appBar: AppBar(
        leading: context.canPop()
            ? null
            : BackButton(onPressed: () => context.go('/ongoing')),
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
          ? const Center(child: CircularProgressIndicator())
          : project == null
          ? const Center(child: Text('This project could not be found.'))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Project Header Section
                  _buildProjectHeader(project, tasks),
                  const SizedBox(height: 24),

                  // Project Description
                  Text('Description', style: AppTextStyle.headline3),
                  const SizedBox(height: 5),
                  Text(
                    project.projectDescription,
                    style: AppTextStyle.bodyText2,
                  ),
                  const SizedBox(height: 24),

                  // Project Timeline
                  _buildProjectTimeline(project),
                  const SizedBox(height: 24),

                  Text('Assigned team', style: AppTextStyle.headline3),
                  const SizedBox(height: 8),
                  ProjectTeam(tasks: tasks),
                  const SizedBox(height: 24),

                  // Tasks Section
                  Text('Tasks', style: AppTextStyle.headline3),
                  const SizedBox(height: 8),
                  _buildTasksList(data, tasks),
                ],
              ),
            ),
    );
  }

  Widget _buildProjectHeader(ProjectModel project, List<TaskModel> tasks) {
    final completed = tasks.where((task) => task.status == 'Completed').length;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(project.projectName, style: AppTextStyle.headline2),

            if (project.createdByName.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Created by ${project.createdByName.trim()}',
                style: AppTextStyle.bodyText2,
              ),
            ],
            const SizedBox(height: 8),
            Text(projectStage(project, tasks).label),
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

  Widget _buildProjectTimeline(ProjectModel project) {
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
                    color: AppColors.greyColor,
                  ),
                ),
                Text(
                  _dateFormat.format(project.createdAt),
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
                    color: AppColors.greyColor,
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

  Widget _buildTasksList(HomeDataProvider data, List<TaskModel> tasks) {
    if (tasks.isEmpty) {
      return Column(
        children: [
          const SizedBox(height: 20),
          Icon(
            Icons.task,
            size: 60,
            color: AppColors.greyColor.withValues(alpha: 0.3),
          ),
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
                          task.status,
                          style: AppTextStyle.bodyText2.copyWith(
                            color: AppColors.whiteColor,
                          ),
                        ),
                        backgroundColor: _getStatusColor(task.status),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Task dates
                  Text(
                    '${_dateFormat.format(task.startDate)} - ${_dateFormat.format(task.endDate)}',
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
                              color: AppColors.greyColor,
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

  bool _updatingTask = false;

  Future<void> _setTaskStatus(
    BuildContext dialogContext,
    TaskModel task,
    String status,
  ) async {
    final session = context.read<HomeDataProvider>();
    final project = session.projects
        .where((item) => item.id == widget.projectId)
        .firstOrNull;
    if (_updatingTask ||
        project == null ||
        !session.canUpdateTask(project, task))
      return;
    _updatingTask = true;
    try {
      await _taskService.updateTaskStatus(
        projectId: widget.projectId,
        taskId: task.id!,
        status: status,
        updateProject: session.canManageProject(project),
      );
      if (dialogContext.mounted) Navigator.pop(dialogContext);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to update task: $error')),
        );
    } finally {
      _updatingTask = false;
    }
  }

  Future<void> _trackTask(
    BuildContext dialogContext,
    TaskModel task, {
    required bool start,
  }) async {
    final session = context.read<HomeDataProvider>();
    if (_updatingTask ||
        session.userId == null ||
        task.assignedUserId != session.userId ||
        session.workspace == null)
      return;
    _updatingTask = true;
    try {
      final time = TaskTimeService(session.workspace!.db);
      if (start) {
        await time.start(widget.projectId, task.id!, session.userId!);
      } else {
        await time.pause(widget.projectId, task.id!);
      }
      if (dialogContext.mounted) Navigator.pop(dialogContext);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to update timer: $error')),
        );
    } finally {
      _updatingTask = false;
    }
  }

  void _showTaskDialog(TaskModel task) {
    showDialog(
      context: context,
      builder: (dialogContext) => Consumer<HomeDataProvider>(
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
          return AlertDialog(
            scrollable: true,
            title: Text(current.title),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Planned: ${_dateFormat.format(current.startDate)} – ${_dateFormat.format(current.endDate)}',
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
                if (current.status == 'Completed') ...[
                  const Text('Task completed'),
                  if (canUpdate)
                    OutlinedButton.icon(
                      onPressed: () =>
                          _setTaskStatus(dialogContext, current, 'Ongoing'),
                      icon: const Icon(Icons.replay),
                      label: const Text('Reopen Task'),
                    ),
                ] else if (canUpdate) ...[
                  if (canTrack)
                    FilledButton.icon(
                      onPressed: () =>
                          _trackTask(dialogContext, current, start: !running),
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
                  if (current.status == 'Ongoing') ...[
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: () =>
                          _setTaskStatus(dialogContext, current, 'Completed'),
                      icon: const Icon(Icons.check),
                      label: const Text('Complete Task'),
                    ),
                  ],
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }
}
