import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../models/daily_team_report.dart';
import '../models/work_schedule.dart';
import '../provider/home_data_provider.dart';

class HomeTeamOverview extends StatelessWidget {
  const HomeTeamOverview({
    super.key,
    required this.data,
    required this.now,
    required this.highlight,
  });

  final HomeDataProvider data;
  final DateTime now;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final owner = data.isOwner;
    final route = owner ? '/today' : '/today?view=team';
    final title = owner
        ? 'Team overview'
        : data.departmentLabels[data.departmentId]?.name ?? 'My department';
    final loading =
        data.departmentsLoading || data.timeLoading || data.completionsLoading;
    final hasError =
        data.departmentsError != null ||
        data.timeError != null ||
        data.completionsError != null;
    final totals = DayTotals();
    final departments = <({String id, String name, DayTotals totals})>[];
    if (!loading && !hasError) {
      final report = DailyTeamReport(
        projects: data.projects,
        tasksFor: data.tasksFor,
        entries: data.timeEntries,
        history: data.taskCompletions,
        day: WorkSchedule.local(now),
        now: now,
        ownerId: data.access?.ownerUid,
      );
      for (final entry in data.departmentLabels.entries) {
        if (!owner && entry.key != data.departmentId) continue;
        final department = report.department(entry.key);
        totals.add(department);
        departments.add((
          id: entry.key,
          name: entry.value.name,
          totals: department,
        ));
      }
      departments.sort((a, b) {
        final overdue = b.totals.overdue.compareTo(a.totals.overdue);
        if (overdue != 0) return overdue;
        final due = b.totals.due.compareTo(a.totals.due);
        return due != 0 ? due : a.name.compareTo(b.name);
      });
    }
    final foreground = highlight ? Colors.white : colors.onSurface;
    final secondary = highlight
        ? const Color(0xFFCFE9DF)
        : colors.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            gradient: highlight
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF103C34), Color(0xFF0D634B)],
                  )
                : null,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 12, 15, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => context.go(route),
                      style: highlight
                          ? TextButton.styleFrom(
                              foregroundColor: const Color(0xFFD3F3E5),
                            )
                          : null,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                      iconAlignment: IconAlignment.end,
                      label: Text(owner ? 'View progress' : 'Team progress'),
                    ),
                  ],
                ),
                if (loading)
                  Text('Loading progress…', style: TextStyle(color: secondary))
                else if (hasError)
                  Text(
                    'Team progress is temporarily unavailable.',
                    style: TextStyle(color: secondary),
                  )
                else ...[
                  const SizedBox(height: 5),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 16,
                    runSpacing: 10,
                    children: [
                      for (final (value, label) in [
                        ('${totals.due}', 'Due today'),
                        ('${totals.completed}', 'Completed'),
                        ('${totals.overdue}', 'Overdue'),
                      ])
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              value,
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: foreground,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              label,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: secondary,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        if (owner && !loading && !hasError) ...[
          const SizedBox(height: 18),
          Text(
            'Departments',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Material(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: departments.isEmpty
                ? ListTile(
                    leading: const Icon(Icons.groups_outlined),
                    title: const Text('No departments yet'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/departments'),
                  )
                : Column(
                    children: [
                      for (final (index, dept)
                          in departments.take(3).indexed) ...[
                        if (index > 0)
                          const Divider(height: 1, indent: 16, endIndent: 16),
                        ListTile(
                          leading: Icon(
                            Icons.groups_outlined,
                            color: colors.primary,
                          ),
                          title: Text(
                            dept.name,
                            style: theme.textTheme.titleSmall,
                          ),
                          subtitle: Text(
                            dept.totals.due == 0
                                ? 'No tasks due today'
                                : '${dept.totals.doneDue} of ${dept.totals.due} due tasks done',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.go(
                            Uri(
                              path: '/today',
                              queryParameters: {'department': dept.id},
                            ).toString(),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ],
    );
  }
}
