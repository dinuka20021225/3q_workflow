import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:flutter/material.dart';
import 'package:percent_indicator/percent_indicator.dart';
// ignore: depend_on_referenced_packages
import 'package:intl/intl.dart';

class ProjectDetailPage extends StatefulWidget {
  final ProjectModel projectModel;
  final TaskModel? taskModel;

  const ProjectDetailPage({
    super.key,
    required this.projectModel,
    this.taskModel,
  });

  @override
  State<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends State<ProjectDetailPage> {
  final TaskService _taskService = TaskService();
  final DateFormat _dateFormat = DateFormat('MMM dd, yyyy');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      appBar: AppBar(
        backgroundColor: AppColors.whiteColor,
        foregroundColor: AppColors.whiteColor,
        surfaceTintColor: AppColors.whiteColor,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Project Header Section
            _buildProjectHeader(),
            const SizedBox(height: 24),

            // Project Description
            Text('Description', style: AppTextStyle.headline3),
            const SizedBox(height: 5),
            Text(
              widget.projectModel.projectDescription,
              style: AppTextStyle.bodyText2,
            ),
            const SizedBox(height: 24),

            // Project Timeline
            _buildProjectTimeline(),
            const SizedBox(height: 24),

            // Tasks Section
            Text(
              'Tasks',
              style: AppTextStyle.headline3,
            ),
            const SizedBox(height: 8),
            _buildTasksList(),
          ],
        ),
      ),
    );
  }

  Widget _buildProjectHeader() {
    return StreamBuilder<List<TaskModel>>(
      stream: _taskService.getTasksForProject(widget.projectModel.id!),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const CircularProgressIndicator();
        }

        final tasks = snapshot.data!;
        final completedTasks =
            tasks.where((task) => task.status == 'Completed').length;
        final ongoingTasks =
            tasks.where((task) => task.status == 'Ongoing').length;

        // Calculate progress (ongoing tasks count as 50% complete)
        final percent = tasks.isEmpty
            ? 0.0
            : (completedTasks + (ongoingTasks * 0.5)) / tasks.length;

        return Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.projectModel.projectName.toUpperCase(),
                    style: AppTextStyle.headline2,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${tasks.length} tasks • $completedTasks completed • $ongoingTasks ongoing',
                    style: AppTextStyle.bodyText1,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            CircularPercentIndicator(
              radius: 40.0,
              lineWidth: 8.0,
              percent: percent,
              center: Text(
                '${(percent * 100).toInt()}%',
                style: AppTextStyle.headline3,
              ),
              progressColor: AppColors.primaryColor,
              backgroundColor: AppColors.onlineColor,
            ),
          ],
        );
      },
    );
  }

  Widget _buildProjectTimeline() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Project Timeline',
          style: AppTextStyle.headline3,
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                  _dateFormat.format(widget.projectModel.createdAt),
                  style: AppTextStyle.bodyText2,
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Last Updated',
                  style: AppTextStyle.bodyText1.copyWith(
                    color: AppColors.greyColor,
                  ),
                ),
                Text(
                  _dateFormat.format(widget.projectModel.updatedAt),
                  style: AppTextStyle.bodyText2,
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTasksList() {
    return StreamBuilder<List<TaskModel>>(
      stream: _taskService.getTasksForProject(widget.projectModel.id!),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final tasks = snapshot.data!;
        if (tasks.isEmpty) {
          return Column(
            children: [
              const SizedBox(height: 20),
              Icon(Icons.task,
                  size: 60, color: AppColors.greyColor.withOpacity(0.3)),
              const SizedBox(height: 10),
              Text('No tasks yet', style: AppTextStyle.bodyText1),
              const SizedBox(height: 5),
              Text(
                'Add your first task by clicking the + button',
                style:
                    AppTextStyle.bodyText2.copyWith(color: AppColors.greyColor),
              ),
            ],
          );
        }

        return Column(
          children: tasks.map((task) {
            return GestureDetector(
              onTap: () => _showTaskDialog(task),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: AppColors.whiteColor,
                  border: Border.all(width: 1, color: AppColors.blackColor),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.blackColor,
                      blurRadius: 0,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Task title and status
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              task.title,
                              style: AppTextStyle.headline3.copyWith(
                                decoration: task.status == 'Completed'
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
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
                      if (task.assignedUserName != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (task.assignedUserImage != null)
                              CircleAvatar(
                                radius: 16,
                                backgroundImage:
                                    NetworkImage(task.assignedUserImage!),
                              ),
                            if (task.assignedUserImage != null)
                              const SizedBox(width: 8),
                            Text(
                              'Assigned to: ${task.assignedUserName}',
                              style: AppTextStyle.bodyText2.copyWith(
                                color: AppColors.greyColor,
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
      },
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Completed':
        return Colors.green;
      case 'Ongoing':
        return Colors.orange;
      default:
        return AppColors.primaryColor;
    }
  }

  void _showTaskDialog(TaskModel task) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
              else ...[
                if (task.status != 'Ongoing')
                  ElevatedButton.icon(
                    icon: const Icon(
                      Icons.play_arrow,
                      color: AppColors.whiteColor,
                    ),
                    label: const Text(
                      "Mark as Ongoing",
                      style: TextStyle(
                        color: AppColors.whiteColor,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    onPressed: () async {
                      await _taskService.updateTaskStatus(
                        projectId: widget.projectModel.id!,
                        taskId: task.id!,
                        status: 'Ongoing',
                      );
                      Navigator.pop(context);
                    },
                  ),
                if (task.status != 'Ongoing') const SizedBox(height: 8),
                ElevatedButton.icon(
                  icon: const Icon(
                    Icons.check,
                    color: AppColors.whiteColor,
                  ),
                  label: const Text(
                    "Mark as Completed",
                    style: TextStyle(
                      color: AppColors.whiteColor,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryColor,
                    minimumSize: const Size(double.infinity, 48),
                  ),
                  onPressed: () async {
                    await _taskService.updateTaskStatus(
                      projectId: widget.projectModel.id!,
                      taskId: task.id!,
                      status: 'Completed',
                    );
                    Navigator.pop(context);
                  },
                ),
                if (task.status == 'Ongoing') const SizedBox(height: 8),
                if (task.status == 'Ongoing')
                  ElevatedButton.icon(
                    icon: const Icon(
                      Icons.replay,
                      color: AppColors.whiteColor,
                    ),
                    label: const Text(
                      "Mark as Not Started",
                      style: TextStyle(
                        color: AppColors.whiteColor,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    onPressed: () async {
                      await _taskService.updateTaskStatus(
                        projectId: widget.projectModel.id!,
                        taskId: task.id!,
                        status:
                            'Not Started', // or whatever your default status is
                      );
                      Navigator.pop(context);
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
