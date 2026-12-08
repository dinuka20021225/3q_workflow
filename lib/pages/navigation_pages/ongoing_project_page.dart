import '../../models/project_priority.dart';
import '../../models/project_stage.dart';

import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:_3q_workflow/routers/route_paths.dart';
import 'package:_3q_workflow/widgets/project_actions_menu.dart';
import 'package:_3q_workflow/widgets/project_card.dart';
import 'package:_3q_workflow/widgets/project_deadline_clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../widgets/loading_status.dart';

class OngoingProjectPage extends StatefulWidget {
  const OngoingProjectPage({super.key, this.stage, this.urgentOnly = false});

  final ProjectStage? stage;
  final bool urgentOnly;
  bool get completed => stage == ProjectStage.finished;
  bool get notStarted => stage == ProjectStage.notStarted;

  @override
  State<OngoingProjectPage> createState() => _OngoingProjectPageState();
}

class _OngoingProjectPageState extends State<OngoingProjectPage> {
  bool _showOnlyMyTasks = false;

  @override
  Widget build(BuildContext context) => widget.completed
      ? _build(context, DateTime.now())
      : ProjectDeadlineClock(builder: _build);

  Widget _build(BuildContext context, DateTime now) {
    final data = context.watch<HomeDataProvider>();
    final colors = Theme.of(context).colorScheme;
    final visibleProjects = data.projects.where((project) {
      final stage = data.stageFor(project);
      return (widget.stage == null
              ? stage != ProjectStage.finished
              : stage == widget.stage) &&
          (!widget.urgentOnly || project.isUrgent) &&
          (!_showOnlyMyTasks || data.hasTaskForCurrentUser(project));
    }).toList();
    final ranked = widget.completed
        ? null
        : prioritizeProjects(visibleProjects, data.tasksFor, now: now);
    final error = data.accessError ?? data.projectsError;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.urgentOnly
              ? 'Urgent Projects'
              : widget.stage == null
              ? 'Projects'
              : '${widget.stage!.label} Projects',
          style: AppTextStyle.headline2,
        ),
        actions: [
          // Filter toggle button
          if (!widget.completed && data.userId != null && !data.isUnassigned)
            IconButton(
              icon: Icon(
                _showOnlyMyTasks ? Icons.filter_alt : Icons.filter_alt_outlined,
                color: _showOnlyMyTasks
                    ? colors.primary
                    : colors.onSurfaceVariant,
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: widget.stage == null && !widget.urgentOnly,
                    onSelected: (selected) {
                      if (selected) context.go('/projects');
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Urgent'),
                    selected: widget.urgentOnly,
                    onSelected: (selected) {
                      if (selected) context.go('/urgent-projects');
                    },
                  ),
                  for (final stage in ProjectStage.values)
                    ChoiceChip(
                      label: Text(stage.label),
                      selected: widget.stage == stage,
                      onSelected: (selected) {
                        if (selected)
                          context.go(switch (stage) {
                            ProjectStage.notStarted => '/not-started',
                            ProjectStage.ongoing => '/ongoing',
                            ProjectStage.finished => '/finished',
                          });
                      },
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: data.isUnassigned
                    ? Center(
                        child: Text(
                          widget.completed
                              ? 'Finished projects will appear once you join a department.'
                              : 'Projects will appear once you join a department.',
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
                    ? const LoadingStatus('Loading projects…')
                    : visibleProjects.isEmpty
                    ? _buildEmptyState()
                    : ListView.separated(
                        key: PageStorageKey((widget.stage, widget.urgentOnly)),
                        itemCount: visibleProjects.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 15),
                        itemBuilder: (context, index) {
                          final project =
                              ranked?[index].project ?? visibleProjects[index];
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
                            isAdmin: data.canEditProject(project),
                            priority: ranked?[index].priority,
                            now: now,
                            viewerId: data.userId,
                            showCompletedDate: widget.completed,
                            onDelete: data.canDeleteProject(project)
                                ? () => confirmProjectDeletion(context, project)
                                : null,
                            onTap: () =>
                                context.push(projectLocation(project.id!)),
                          );
                        },
                      ),
              ),
            ),
          ),
        ],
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
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 16),
          Text(
            _showOnlyMyTasks
                ? 'No projects assigned to you'
                : widget.completed
                ? 'No finished projects'
                : widget.notStarted
                ? 'No projects waiting to start'
                : widget.urgentOnly
                ? 'No urgent projects'
                : widget.stage == ProjectStage.ongoing
                ? 'No ongoing projects'
                : 'No active projects',
            style: AppTextStyle.headline3,
          ),
        ],
      ),
    );
  }
}
