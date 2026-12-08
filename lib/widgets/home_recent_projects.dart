import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../models/project_model.dart';
import '../models/project_stage.dart';
import '../models/task_model.dart';
import '../models/work_schedule.dart';
import '../provider/home_data_provider.dart';
import '../routers/route_paths.dart';
import 'urgent_project_label.dart';

class HomeRecentProjects extends StatelessWidget {
  const HomeRecentProjects({
    super.key,
    required this.data,
    required this.highlightedProjectIds,
  });

  final HomeDataProvider data;
  final Set<String> highlightedProjectIds;

  @override
  Widget build(BuildContext context) {
    final recent =
        <({ProjectModel project, ProjectStage stage, DateTime updated})>[];
    var anyHighlighted = false;
    final departmentId = data.departmentId;
    final uid = data.userId;
    final canSeeDepartment = data.access?.head == true;
    for (final project in data.projects) {
      final id = project.id;
      if (id == null) continue;
      if (data.workspace != null &&
          !data.isOwner &&
          project.departmentId != departmentId) {
        continue;
      }
      final tasks = data.tasksFor(id);
      if (!data.isOwner &&
          !canSeeDepartment &&
          (uid == null || !tasks.any((task) => task.assignedUserId == uid))) {
        continue;
      }
      if (highlightedProjectIds.contains(id)) {
        anyHighlighted = true;
        continue;
      }
      recent.add((
        project: project,
        stage: projectStage(project, tasks),
        updated: _lastActivity(project, tasks),
      ));
    }
    if (recent.isEmpty && anyHighlighted) return const SizedBox.shrink();
    recent.sort((a, b) {
      final updated = b.updated.compareTo(a.updated);
      if (updated != 0) return updated;
      final created = b.project.createdAt.compareTo(a.project.createdAt);
      return created != 0 ? created : a.project.id!.compareTo(b.project.id!);
    });
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                'Recent Projects',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              TextButton.icon(
                onPressed: () => context.go('/projects'),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: const Text('See all'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (recent.isEmpty)
            Text('No recent projects', style: theme.textTheme.bodyMedium)
          else
            for (final (index, item) in recent.take(3).indexed) ...[
              if (index > 0) const SizedBox(height: 8),
              _RecentProjectTile(
                project: item.project,
                stage: item.stage,
                updated: item.updated,
              ),
            ],
        ],
      ),
    );
  }

  DateTime _lastActivity(ProjectModel project, List<TaskModel> tasks) {
    var latest = project.updatedAt.isBefore(project.createdAt)
        ? project.createdAt
        : project.updatedAt;
    for (final task in tasks) {
      for (final time in [
        task.lastUpdated,
        task.actualEndDate,
        task.actualStartDate,
      ]) {
        if (time != null && time.isAfter(latest)) latest = time;
      }
    }
    return latest;
  }
}

class _RecentProjectTile extends StatelessWidget {
  const _RecentProjectTile({
    required this.project,
    required this.stage,
    required this.updated,
  });

  final ProjectModel project;
  final ProjectStage stage;
  final DateTime updated;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final localDate = WorkSchedule.local(updated);
    final date = MaterialLocalizations.of(context).formatMediumDate(localDate);
    return Material(
      color: dark ? colors.surfaceContainer : Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: dark ? 0 : 1,
      shadowColor: const Color(0x24162F23),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(projectLocation(project.id!)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: dark
                      ? colors.primaryContainer
                      : const Color(0xFFD9F3E8),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    stage == ProjectStage.finished
                        ? Icons.check_circle_outline
                        : Icons.folder_outlined,
                    size: 18,
                    color: colors.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 7,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          project.projectName,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (project.isUrgent) const UrgentProjectLabel(),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${project.review?.pending == true ? project.review!.label : stage.label} · Updated $date',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
