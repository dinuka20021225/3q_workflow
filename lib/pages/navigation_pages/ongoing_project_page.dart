import '../../models/project_model.dart';

import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:_3q_workflow/routers/route_paths.dart';
import 'package:_3q_workflow/widgets/function.dart';
import 'package:_3q_workflow/widgets/helper_function.dart';
import 'package:_3q_workflow/widgets/project_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class OngoingProjectPage extends StatefulWidget {
  const OngoingProjectPage({super.key, this.completed = false});

  final bool completed;

  @override
  State<OngoingProjectPage> createState() => _OngoingProjectPageState();
}

class _OngoingProjectPageState extends State<OngoingProjectPage> {
  late final ProjectService _projectService = ProjectService();
  bool _showOnlyMyTasks = false;

  Future<void> _deleteProject(ProjectModel project) async {
    if (!context.read<HomeDataProvider>().canManageProject(project)) return;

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

    if (confirm != true ||
        !mounted ||
        !context.read<HomeDataProvider>().canManageProject(project))
      return;

    try {
      await _projectService.deleteProjectWithTasks(project.id!);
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
    final data = context.watch<HomeDataProvider>();
    final visibleProjects = data.projects
        .where(
          (project) =>
              data.isCompleted(project) == widget.completed &&
              (!_showOnlyMyTasks || data.hasTaskForCurrentUser(project)),
        )
        .toList();
    final error = data.projectsError;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.completed ? 'Finished Projects' : 'Ongoing Projects',
          style: AppTextStyle.headline2,
        ),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(
            56 + (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0, 32),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Ongoing'),
                  selected: !widget.completed,
                  onSelected: (selected) {
                    if (selected) context.go('/ongoing');
                  },
                ),
                ChoiceChip(
                  label: const Text('Finished'),
                  selected: widget.completed,
                  onSelected: (selected) {
                    if (selected) context.go('/finished');
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          // Filter toggle button
          if (!widget.completed && data.userId != null && !data.isUnassigned)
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
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: data.isUnassigned
              ? Center(
                  child: Text(
                    widget.completed
                        ? 'Finished projects will appear once you join a department.'
                        : 'Ongoing projects will appear once you join a department.',
                    textAlign: TextAlign.center,
                  ),
                )
              : error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Unable to load projects: $error'),
                      TextButton(
                        onPressed: data.retry,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : data.projectsLoading
              ? const Center(child: CircularProgressIndicator())
              : visibleProjects.isEmpty
              ? _buildEmptyState()
              : ListView.separated(
                  key: PageStorageKey(
                    widget.completed ? 'finished-projects' : 'ongoing-projects',
                  ),
                  itemCount: visibleProjects.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 15),
                  itemBuilder: (context, index) {
                    final project = visibleProjects[index];
                    final tasks = data.tasksFor(project.id);
                    return ProjectCard(
                      project: widget.completed
                          ? project.copyWith(
                              isCompleted: true,
                              completedDate:
                                  project.completedDate ??
                                  calculateProjectCompletionDate(tasks),
                            )
                          : project,
                      createdAt: project.createdAt,
                      tasks: tasks,
                      isAdmin: data.canManageProject(project),
                      showCompletedDate: widget.completed,
                      onDelete: () => _deleteProject(project),
                      onTap: () => context.push(projectLocation(project.id!)),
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
                : widget.completed
                ? FontAwesomeIcons.circleCheck.data
                : FontAwesomeIcons.listCheck.data,
            size: 60,
            color: AppColors.greyColor.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            _showOnlyMyTasks
                ? 'No projects assigned to you'
                : widget.completed
                ? 'No finished projects'
                : 'No ongoing projects',
            style: AppTextStyle.headline3,
          ),
          const SizedBox(height: 8),
          Text(
            _showOnlyMyTasks
                ? 'You don\'t have any assigned tasks in ongoing projects.'
                : widget.completed
                ? 'All projects are still ongoing or no tasks have been completed.'
                : 'All projects are completed or no tasks have been added.',
            style: AppTextStyle.bodyText1,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
