import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/widgets/function.dart';
import 'package:_3q_workflow/widgets/helper_function.dart';
import 'package:_3q_workflow/widgets/project_card.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

class FinishedProjectPage extends StatefulWidget {
  const FinishedProjectPage({super.key});

  @override
  State<FinishedProjectPage> createState() => _FinishedProjectPageState();
}

class _FinishedProjectPageState extends State<FinishedProjectPage> {
  final ProjectService _projectService = ProjectService();
  final TaskService _taskService = TaskService();
  final AuthService _authService = AuthService();
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _checkAdminStatus();
  }

  Future<void> _checkAdminStatus() async {
    final isAdmin = await _authService.isAdmin();
    setState(() {
      _isAdmin = isAdmin;
    });
  }

  Future<void> _deleteProject(String projectId) async {
    if (!_isAdmin) {
      if (mounted) {
        UtilsFunctions()
            .showSnackBar(context, "Only administrators can delete projects");
      }
      return;
    }

    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Deletion'),
        content: const Text(
            'This will permanently delete the project and all its tasks.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (!confirm) return;

    try {
      await _projectService.deleteProjectWithTasks(projectId);
      if (mounted) {
        UtilsFunctions().showSnackBar(context, "Project deleted successfully!");
      }
    } catch (e) {
      if (mounted) {
        UtilsFunctions().showSnackBar(context, "Deletion Error: $e");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.whiteColor,
        foregroundColor: AppColors.blackColor,
        surfaceTintColor: AppColors.whiteColor,
        title: Text("Finished Projects", style: AppTextStyle.headline2),
      ),
      backgroundColor: AppColors.whiteColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: StreamBuilder<List<ProjectModel>>(
            stream: _projectService.getProjectsStream(),
            builder: (context, projectSnapshot) {
              if (projectSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (!projectSnapshot.hasData || projectSnapshot.data!.isEmpty) {
                return _buildEmptyState();
              }

              return FutureBuilder<List<Widget>>(
                future: _buildFinishedProjects(projectSnapshot.data!),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  return snapshot.data!.isEmpty
                      ? _buildEmptyState()
                      : ListView(children: snapshot.data!);
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Future<List<Widget>> _buildFinishedProjects(
      List<ProjectModel> projects) async {
    final widgets = <Widget>[];

    for (final project in projects) {
      final tasks = await _taskService.getTasksOnce(project.id!);
      final completed =
          tasks.where((task) => task.status == 'Completed').length;
      final totalTasks = tasks.length;

      // Only include projects with at least one task that's 100% complete
      if (totalTasks > 0 && completed == totalTasks) {
        // Calculate the completion date (latest task completion date)
        final completionDate = calculateProjectCompletionDate(tasks);

        // Create a copy of the project with the completion date set
        final completedProject = project.copyWith(
          isCompleted: true,
          completedDate: completionDate ?? DateTime.now(),
        );

        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 15),
            child: ProjectCard(
              project: completedProject,
              tasks: tasks,
              isAdmin: _isAdmin,
              onDelete: () => _deleteProject(project.id!),
              onTap: () => context.push('/projectDetail', extra: {
                'project': completedProject,
                'task': null,
              }),
              showCompletedDate: true,
            ),
          ),
        );
      }
    }

    return widgets;
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            FontAwesomeIcons.circleCheck,
            size: 60,
            color: AppColors.greyColor.withOpacity(0.5),
          ),
          const SizedBox(height: 10),
          Text(
            'No finished projects',
            style: AppTextStyle.headline3,
          ),
          const SizedBox(height: 10),
          Text(
            'All projects are still ongoing or no tasks completed yet.',
            style: AppTextStyle.bodyText1,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
