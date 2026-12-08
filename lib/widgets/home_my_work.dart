import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/personal_project_work.dart';
import '../models/task_schedule.dart';
import '../models/task_time_entry.dart';
import '../models/work_schedule.dart';
import '../provider/home_data_provider.dart';
import '../routers/route_paths.dart';
import 'project_actions_menu.dart';
import 'project_deadline_clock.dart';

void _openTask(BuildContext context, PersonalProjectWork work) {
  context.push(projectLocation(work.project.id!, taskId: work.task.id!));
}

Color _workMint(ThemeData theme) => theme.brightness == Brightness.dark
    ? theme.colorScheme.primaryContainer
    : const Color(0xFFD9F3E8);

class HomeRunningTask extends StatelessWidget {
  const HomeRunningTask({super.key, required this.work, required this.entry});

  final PersonalProjectWork work;
  final TaskTimeEntry? entry;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const mint = Color(0xFFD6F4E7);
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Running task', style: text.labelMedium?.copyWith(color: mint)),
        const SizedBox(height: 4),
        Text(
          work.task.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: text.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        ProjectDeadlineClock(
          interval: entry?.startedAt == null
              ? const Duration(minutes: 1)
              : const Duration(seconds: 1),
          builder: (context, now) {
            final counting = WorkSchedule.isWorking(now);
            final duration = entry?.startedAt == null
                ? null
                : entry?.workingTime(now: now);
            final state = counting ? 'In progress' : 'Outside working hours';
            return Row(
              children: [
                Icon(
                  Icons.circle,
                  size: 8,
                  color: counting
                      ? const Color(0xFF68E4AD)
                      : const Color(0xFFF7CD86),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    duration == null ? state : '$state · ${_elapsed(duration)}',
                    style: text.labelMedium?.copyWith(color: Colors.white),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
    final action = DecoratedBox(
      decoration: BoxDecoration(
        color: mint,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.play_arrow_outlined,
              size: 16,
              color: Color(0xFF094F3C),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                'Open timer',
                style: text.labelMedium?.copyWith(
                  color: const Color(0xFF094F3C),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Material(
      borderRadius: BorderRadius.circular(17),
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF123932), Color(0xFF10644C)],
            begin: Alignment.centerLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: InkWell(
          onTap: () => _openTask(context, work),
          child: Stack(
            children: [
              PositionedDirectional(
                end: -19,
                top: -54,
                child: ExcludeSemantics(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.055),
                      shape: BoxShape.circle,
                    ),
                    child: const SizedBox.square(dimension: 142),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(13),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(9),
                        child: Icon(
                          Icons.play_arrow_outlined,
                          color: mint,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final scale =
                              MediaQuery.textScalerOf(context).scale(12) / 12;
                          if (constraints.maxWidth >= 275 * scale) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(child: title),
                                const SizedBox(width: 8),
                                action,
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              title,
                              const SizedBox(height: 8),
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: action,
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _elapsed(Duration elapsed) {
    final minutes = elapsed.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = elapsed.inSeconds.remainder(60).toString().padLeft(2, '0');
    return elapsed.inHours == 0
        ? '$minutes:$seconds'
        : '${elapsed.inHours}:$minutes:$seconds';
  }
}

class HomeMyWork extends StatelessWidget {
  const HomeMyWork({
    super.key,
    required this.projects,
    required this.counts,
    required this.now,
  });

  final List<PersonalProjectWork> projects;
  final PersonalWorkCounts counts;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(
              'My Work',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -0.55),
            ),
            TextButton.icon(
              onPressed: () => context.go('/today?view=my-work'),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_rounded, size: 17),
              label: const Text('See my tasks', textAlign: TextAlign.end),
            ),
          ],
        ),
        if (projects.isNotEmpty) ...[
          const SizedBox(height: 2),
          _PrioritySummary(counts: counts),
          const SizedBox(height: 12),
        ],
        for (final (index, work) in projects.indexed) ...[
          if (index > 0) const SizedBox(height: 9),
          _WorkspaceProjectCard(work: work, now: now),
        ],
        if (projects.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('No assigned work in ongoing projects.'),
          ),
      ],
    );
  }
}

class _PrioritySummary extends StatelessWidget {
  const _PrioritySummary({required this.counts});

  final PersonalWorkCounts counts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final badges = [
      (
        '${counts.overdue} overdue',
        Icons.error_outline,
        dark ? const Color(0xFF4B252D) : const Color(0xFFFBE9EC),
        dark ? const Color(0xFFFFB3BF) : const Color(0xFFA2162C),
      ),
      (
        '${counts.dueToday} due today',
        Icons.event_outlined,
        dark ? const Color(0xFF47361D) : const Color(0xFFFFF1D9),
        dark ? const Color(0xFFFFCB83) : const Color(0xFF7B4A09),
      ),
      (
        '${counts.upcoming} upcoming',
        Icons.calendar_month_outlined,
        _workMint(theme),
        theme.colorScheme.onPrimaryContainer,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(12) / 12;
        final wide = constraints.maxWidth >= 325 * textScale;
        final width = wide ? (constraints.maxWidth - 16) / 3 : null;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (text, icon, background, foreground) in badges)
              SizedBox(
                width: width,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 9,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, color: foreground, size: 16),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            text,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: foreground,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _WorkspaceProjectCard extends StatelessWidget {
  const _WorkspaceProjectCard({required this.work, required this.now});

  final PersonalProjectWork work;
  final DateTime now;

  String _deadline() {
    final today = taskCalendarDate(now);
    final dueDay = taskCalendarDate(work.due);
    final wall = WorkSchedule.local(work.due);
    final time = DateFormat('h:mm a').format(wall);
    return switch (work.priority) {
      PersonalWorkPriority.overdue =>
        'Overdue · ${DateFormat('MMM d').format(wall)} · $time',
      PersonalWorkPriority.dueToday => 'Due today · $time',
      _ when dueDay == today.add(const Duration(days: 1)) => 'Tomorrow · $time',
      _ => '${DateFormat('EEE, MMM d').format(wall)} · $time',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final urgent = work.project.isUrgent;
    final red = dark ? const Color(0xFFFF8FA4) : const Color(0xFFC82148);
    final amber = dark ? const Color(0xFFF7BC69) : const Color(0xFF9A600E);
    final deadlineColor =
        urgent || work.priority == PersonalWorkPriority.overdue
        ? red
        : work.priority == PersonalWorkPriority.upcoming
        ? colors.onSurfaceVariant
        : amber;
    final accent = urgent || work.priority != PersonalWorkPriority.upcoming;
    final otherTasks = work.taskCount - work.completed - 1;
    final canEdit = context.select<HomeDataProvider, bool>(
      (data) => data.canEditProject(work.project),
    );
    return Material(
      color: dark ? colors.surfaceContainer : Colors.white,
      elevation: dark ? 0 : 2,
      shadowColor: const Color(0x30162F23),
      borderRadius: BorderRadius.circular(15),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (accent)
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              child: ColoredBox(
                color: deadlineColor,
                child: const SizedBox(width: 3),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 11, 11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: _workMint(theme),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(9),
                    child: Icon(
                      Icons.folder_open_outlined,
                      size: 21,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 7,
                              runSpacing: 3,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  work.project.projectName,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.37,
                                  ),
                                ),
                                if (urgent)
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: red,
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      child: Text(
                                        'Urgent',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: dark
                                                  ? const Color(0xFF3C0917)
                                                  : Colors.white,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (canEdit)
                            SizedBox(
                              width: 34,
                              height: 32,
                              child: ProjectActionsMenu(project: work.project),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Next task: ${work.task.title}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 5,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 14,
                                color: deadlineColor,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  _deadline(),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: deadlineColor,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          TextButton.icon(
                            onPressed: () => _openTask(context, work),
                            style: TextButton.styleFrom(
                              backgroundColor: _workMint(theme),
                              foregroundColor: colors.onPrimaryContainer,
                              minimumSize: const Size(0, 30),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                              ),
                              visualDensity: VisualDensity.compact,
                              textStyle: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 15,
                            ),
                            iconAlignment: IconAlignment.end,
                            label: const Text('Open task'),
                          ),
                        ],
                      ),
                      Text(
                        'My tasks · ${work.completed} of ${work.taskCount} complete',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Expanded(
                            child: ExcludeSemantics(
                              child: LinearProgressIndicator(
                                value: work.completed / work.taskCount,
                                minHeight: 5,
                                borderRadius: BorderRadius.circular(5),
                                backgroundColor: colors.outlineVariant,
                              ),
                            ),
                          ),
                          if (otherTasks > 0) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '+$otherTasks more ${otherTasks == 1 ? 'task' : 'tasks'}',
                                style: theme.textTheme.labelSmall,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
