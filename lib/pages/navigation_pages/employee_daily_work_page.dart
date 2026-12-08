import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/daily_task_activity.dart';
import '../../models/task_time_entry.dart';
import '../../models/work_review.dart';
import '../../models/work_schedule.dart';
import '../../provider/home_data_provider.dart';
import '../../provider/employee_review_history.dart';
import '../../widgets/activity_date_picker.dart';
import '../../widgets/daily_task_card.dart';
import '../../widgets/daily_work_progress.dart';
import '../../widgets/loading_status.dart';
import '../../widgets/user_avatar.dart';

class EmployeeDailyWorkPage extends StatefulWidget {
  const EmployeeDailyWorkPage({
    super.key,
    required this.employeeId,
    required this.day,
    this.departmentId,
    this.includeDueTasks = false,
  });

  final String employeeId;
  final DateTime day;
  final String? departmentId;
  final bool includeDueTasks;

  @override
  State<EmployeeDailyWorkPage> createState() => _EmployeeDailyWorkPageState();
}

class _EmployeeDailyWorkPageState extends State<EmployeeDailyWorkPage> {
  DateTime? _selectedDay;
  late final Timer _tick;
  final _reviews = EmployeeReviewHistory();

  DateTime get _today => WorkSchedule.date(WorkSchedule.local(DateTime.now()));
  DateTime get _day => _selectedDay ?? _today;

  @override
  void initState() {
    super.initState();
    final initialDay = WorkSchedule.date(widget.day);
    _selectedDay = initialDay == _today ? null : initialDay;
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final selected = await showActivityDatePicker(
      context,
      day: _day,
      today: _today,
    );
    if (selected == null || !mounted) return;
    final day = WorkSchedule.date(selected);
    setState(() => _selectedDay = day == _today ? null : day);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    final employee = session.userById(widget.employeeId);
    final departmentId = widget.departmentId;
    final canView =
        session.workspace != null &&
        (session.isOwner ||
            (session.access?.head == true &&
                departmentId == session.departmentId &&
                departmentId != null));
    Widget body;
    if (!canView) {
      body = const Center(child: Text('This activity is unavailable.'));
    } else if (session.usersError != null ||
        session.projectsError != null ||
        session.timeError != null ||
        session.completionsError != null) {
      body = Center(
        child: TextButton(
          onPressed: () {
            session.retry();
            session.retryTime();
            session.retryCompletions();
          },
          child: const Text('Retry loading activity'),
        ),
      );
    } else if (session.usersLoading ||
        session.projectsLoading ||
        session.timeLoading ||
        session.completionsLoading) {
      body = const LoadingStatus('Loading employee activity…');
    } else if (employee == null && departmentId == null) {
      body = const Center(
        child: Text('This employee is no longer in this view.'),
      );
    } else {
      final day = _day;
      body = FutureBuilder<Map<(String, String), EmployeeTaskReview>>(
        key: ValueKey((day, session.userId)),
        future: _reviews.load(
          session,
          employeeId: widget.employeeId,
          day: day,
          departmentId: departmentId,
        ),
        builder: (context, snapshot) {
          final now = DateTime.now();
          final dayEnd = WorkSchedule.atMinute(day, 24 * 60);
          final reviews =
              snapshot.data ?? const <(String, String), EmployeeTaskReview>{};
          final items =
              dailyTaskActivities(
                    projects: session.projects,
                    tasksFor: session.tasksFor,
                    entries: session.timeEntries,
                    history: session.taskCompletions,
                    userId: widget.employeeId,
                    departmentId: departmentId,
                    day: day,
                    now: now,
                    includeAvailable: widget.includeDueTasks,
                    reviews: reviews,
                  )
                  .where(
                    (item) =>
                        item.hasActivity ||
                        (widget.includeDueTasks &&
                            item.dueAt?.isBefore(dayEnd) == true),
                  )
                  .toList();
          final tracked = TaskTimeEntry.totalWorkingTime(
            items.expand((item) => item.entries),
            day: day,
            now: now,
          );
          final waiting = snapshot.connectionState == ConnectionState.waiting;
          final theme = Theme.of(context);
          final goal = WorkSchedule.capacity(day);
          final completed = items.where((item) => item.completedToday).length;
          final submissions = reviews.values.fold(
            0,
            (count, task) => count + task.submissionsOnDay,
          );
          final changeRequests = reviews.values.fold(
            0,
            (count, task) => count + task.changeRequestsOnDay,
          );
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: employee == null
                        ? const Icon(Icons.person_outline)
                        : UserAvatar.forUser(employee, radius: 22),
                    title: Text(
                      employee?.name ?? 'Former member',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: _chooseDate,
                                  icon: const Icon(
                                    Icons.calendar_today_outlined,
                                    size: 18,
                                  ),
                                  label: Text(
                                    MaterialLocalizations.of(context)
                                        .formatFullDate(day),
                                  ),
                                ),
                                if (_selectedDay != null)
                                  TextButton(
                                    onPressed: () =>
                                        setState(() => _selectedDay = null),
                                    child: const Text('Today'),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              goal == Duration.zero
                                  ? 'Day off'
                                  : '${WorkSchedule.format(tracked)} of ${WorkSchedule.format(goal)} tracked',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      WorkingTimeRing(workingTime: tracked, goal: goal),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(
                        label: Text(
                          '$completed ${completed == 1 ? 'task' : 'tasks'} completed',
                        ),
                      ),
                      if (!waiting && !snapshot.hasError) ...[
                        Chip(
                          label: Text(
                            '$submissions ${submissions == 1 ? 'submission' : 'submissions'}',
                          ),
                        ),
                        Chip(
                          label: Text(
                            '$changeRequests ${changeRequests == 1 ? 'change request' : 'change requests'}',
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (waiting)
                    const LoadingStatus(
                      'Loading review history…',
                      compact: true,
                    )
                  else if (snapshot.hasError)
                    TextButton(
                      onPressed: () => setState(_reviews.invalidate),
                      child: const Text('Retry loading review history'),
                    )
                  else if (items.isEmpty)
                    Text(
                      widget.includeDueTasks
                          ? 'No activity or due tasks on this date.'
                          : 'No activity for this day.',
                    ),
                  for (final item in items)
                    DailyTaskCard(
                      key: ValueKey((item.projectId, item.taskId)),
                      activity: item,
                      day: day,
                      showDue: widget.includeDueTasks,
                    ),
                ],
              ),
            ),
          );
        },
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Employee activity')),
      body: SafeArea(child: body),
    );
  }
}
