import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/widgets/function.dart';
import 'package:_3q_workflow/widgets/project_card.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

class OngoingProjectPage extends StatefulWidget {
  const OngoingProjectPage({super.key});

  @override
  State<OngoingProjectPage> createState() => _OngoingProjectPageState();
}

class _OngoingProjectPageState extends State<OngoingProjectPage> {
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
    if (mounted) {
      setState(() {
        _isAdmin = isAdmin;
      });
    }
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
        title: Text("Ongoing Projects", style: AppTextStyle.headline2),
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
                future: _buildOngoingProjects(projectSnapshot.data!),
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

  Future<List<Widget>> _buildOngoingProjects(
      List<ProjectModel> projects) async {
    List<Widget> widgets = [];

    // Sort projects by createdAt in descending order (newest first)
    projects.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    for (final project in projects) {
      final tasks = await _taskService.getTasksOnce(project.id!);
      final completed =
          tasks.where((task) => task.status == 'Completed').length;
      final totalTasks = tasks.length;

      // Only include projects that aren't 100% complete or have no tasks
      if (totalTasks == 0 || completed < totalTasks) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 15),
            child: ProjectCard(
              createdAt: project.createdAt,
              project: project,
              tasks: tasks,
              isAdmin: _isAdmin,
              onDelete: () => _deleteProject(project.id!),
              onTap: () => context.push('/projectDetail', extra: {
                'project': project,
                'task': null,
              }),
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
            FontAwesomeIcons.listCheck,
            size: 60,
            color: AppColors.greyColor.withOpacity(0.5),
          ),
          const SizedBox(height: 16),
          Text(
            'No ongoing projects',
            style: AppTextStyle.headline3,
          ),
          const SizedBox(height: 8),
          Text(
            'All projects are completed or no tasks added yet.',
            style: AppTextStyle.bodyText1,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
