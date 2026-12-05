import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/widgets/function.dart';
import 'package:_3q_workflow/widgets/project_card.dart';
import 'package:material_ui/material_ui.dart';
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
  String? _currentUserId;
  bool _showOnlyMyTasks = false;

  @override
  void initState() {
    super.initState();
    _checkAdminStatus();
    _getCurrentUserId();
  }

  Future<void> _getCurrentUserId() async {
    final user = await _authService.getCurrentUser();
    if (mounted) {
      setState(() {
        _currentUserId = user?.uid;
      });
    }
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
        UtilsFunctions().showSnackBar(
          context,
          "Only administrators can delete projects",
        );
      }
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Deletion'),
        content: const Text(
          'This will permanently delete the project and all its tasks.',
        ),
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

    if (confirm != true) return;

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

  Stream<List<ProjectModel>> _getProjectsStream() {
    if (_showOnlyMyTasks && _currentUserId != null) {
      return _projectService.getOngoingProjectsWithUserTasks(_currentUserId!);
    } else {
      return _projectService.getOngoingProjectsStream();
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
        actions: [
          // Filter toggle button
          if (_currentUserId != null) // Only show filter if user is logged in
            IconButton(
              icon: Icon(
                _showOnlyMyTasks ? Icons.filter_alt : Icons.filter_alt_outlined,
                color: _showOnlyMyTasks
                    ? AppColors.primaryColor
                    : AppColors.greyColor,
              ),
              onPressed: () {
                setState(() {
                  _showOnlyMyTasks = !_showOnlyMyTasks;
                });
              },
              tooltip: _showOnlyMyTasks
                  ? 'Show all projects'
                  : 'Show only my tasks',
            ),
        ],
      ),
      backgroundColor: AppColors.whiteColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: StreamBuilder<List<ProjectModel>>(
            stream: _getProjectsStream(),
            builder: (context, projectSnapshot) {
              if (projectSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (projectSnapshot.hasError) {
                return Center(
                  child: Text(
                    'Unable to load projects: ${projectSnapshot.error}',
                  ),
                );
              }

              if (!projectSnapshot.hasData || projectSnapshot.data!.isEmpty) {
                return _buildEmptyState();
              }

              final projects = projectSnapshot.data!;
              projects.sort((a, b) => b.createdAt.compareTo(a.createdAt));

              return ListView(
                children: projects.map((project) {
                  return StreamBuilder<List<TaskModel>>(
                    stream: _taskService.getTasksForProject(project.id!),
                    builder: (context, taskSnapshot) {
                      if (taskSnapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const SizedBox();
                      }

                      if (taskSnapshot.hasError)
                        return Text(
                          'Unable to load tasks: ${taskSnapshot.error}',
                        );
                      if (!taskSnapshot.hasData) return const SizedBox();

                      final tasks = taskSnapshot.data!;
                      final completed = tasks
                          .where((task) => task.status == 'Completed')
                          .length;
                      final totalTasks = tasks.length;

                      if (totalTasks == 0 || completed < totalTasks) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 15),
                          child: ProjectCard(
                            createdAt: project.createdAt,
                            project: project,
                            tasks: tasks,
                            isAdmin: _isAdmin,
                            onDelete: () => _deleteProject(project.id!),
                            onTap: () {
                              GoRouter.of(context).push(
                                "/projectDetail",
                                extra: {
                                  'project': project,
                                  'task': tasks.isNotEmpty ? tasks.first : null,
                                },
                              );
                            },
                          ),
                        );
                      }
                      return const SizedBox();
                    },
                  );
                }).toList(),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            _showOnlyMyTasks
                ? Icons.assignment_ind
                : FontAwesomeIcons.listCheck.data,
            size: 60,
            color: AppColors.greyColor.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            _showOnlyMyTasks
                ? 'No projects assign to you '
                : 'No ongoing projects',
            style: AppTextStyle.headline3,
          ),
          const SizedBox(height: 8),
          Text(
            _showOnlyMyTasks
                ? 'You don\'t have any assigned tasks in ongoing projects.'
                : 'All projects are completed or no tasks added yet.',
            style: AppTextStyle.bodyText1,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
