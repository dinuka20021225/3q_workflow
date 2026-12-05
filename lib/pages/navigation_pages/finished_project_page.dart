import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/widgets/function.dart';
import 'package:_3q_workflow/widgets/helper_function.dart';
import 'package:_3q_workflow/widgets/project_card.dart';
import 'package:material_ui/material_ui.dart';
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
      return _projectService.getFinishedProjectsWithUserTasks(_currentUserId!);
    } else {
      return _projectService.getProjectsStream();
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

                      if (totalTasks > 0 && completed == totalTasks) {
                        final completionDate = calculateProjectCompletionDate(
                          tasks,
                        );

                        final completedProject = project.copyWith(
                          isCompleted: true,
                          completedDate: completionDate ?? DateTime.now(),
                        );

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 15),
                          child: ProjectCard(
                            project: completedProject,
                            tasks: tasks,
                            isAdmin: _isAdmin,
                            onDelete: () => _deleteProject(project.id!),
                            showCompletedDate: true,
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
          FaIcon(
            FontAwesomeIcons.circleCheck,
            size: 60,
            color: AppColors.greyColor.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 10),
          Text(
            _showOnlyMyTasks
                ? 'No projects assign to you'
                : 'No finished projects',
            style: AppTextStyle.headline3,
          ),
          const SizedBox(height: 10),
          Text(
            _showOnlyMyTasks
                ? 'You don\'t have any assigned tasks in finished projects.'
                : 'All projects are still ongoing or no tasks completed yet.',
            style: AppTextStyle.bodyText1,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
