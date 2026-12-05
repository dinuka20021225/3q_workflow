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
        dailyWorkFor:
            !session.isOwner &&
                session.workspace != null &&
                session.userId != null &&
                task.assignedUserId == session.userId
            ? (uid: session.userId!, projectName: project.projectName)
            : null,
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

  void _showTaskDialog(TaskModel task) {
    final session = context.read<HomeDataProvider>();
    final project = session.projects
        .where((item) => item.id == widget.projectId)
        .firstOrNull;
    final canUpdate = project != null && session.canUpdateTask(project, task);
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          scrollable: true,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Text(task.title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Start: ${_dateFormat.format(task.startDate)}"),
              Text("End: ${_dateFormat.format(task.endDate)}"),
              const SizedBox(height: 8),
              if (task.assignedUserName != null)
                Text("Assigned to: ${task.assignedUserName}"),
              const SizedBox(height: 16),
              if (task.status == 'Completed')
                Row(
                  children: [
                    const Icon(Icons.check_circle, color: Colors.green),
                    const SizedBox(width: 6),
                    const Text("Task is completed"),
                  ],
                )
              else if (canUpdate) ...[
                if (task.status != 'Ongoing')
                  ElevatedButton.icon(
                    icon: const Icon(
                      Icons.play_arrow,
                      color: AppColors.whiteColor,
                    ),
                    label: const Text(
                      "Mark as Ongoing",
                      style: TextStyle(color: AppColors.whiteColor),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    onPressed: () async {
                      await _setTaskStatus(context, task, 'Ongoing');
                    },
                  ),
                if (task.status != 'Ongoing') const SizedBox(height: 8),
                ElevatedButton.icon(
                  icon: const Icon(Icons.check, color: AppColors.whiteColor),
                  label: const Text(
                    "Mark as Completed",
                    style: TextStyle(color: AppColors.whiteColor),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryColor,
                    minimumSize: const Size(double.infinity, 48),
                  ),
                  onPressed: () async {
                    await _setTaskStatus(context, task, 'Completed');
                  },
                ),
                if (task.status == 'Ongoing') const SizedBox(height: 8),
                if (task.status == 'Ongoing')
                  ElevatedButton.icon(
                    icon: const Icon(Icons.replay, color: AppColors.whiteColor),
                    label: const Text(
                      "Mark as Not Started",
                      style: TextStyle(color: AppColors.whiteColor),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    onPressed: () async {
                      await _setTaskStatus(context, task, 'Not Started');
                    },
                  ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Close"),
            ),
          ],
        );
      },
    );
  }
}
