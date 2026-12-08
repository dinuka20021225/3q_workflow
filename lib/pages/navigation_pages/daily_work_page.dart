import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/daily_task_activity.dart';
import '../../models/task_time_entry.dart';
import '../../models/work_review.dart';
import '../../models/work_schedule.dart';
import '../../provider/employee_review_history.dart';
import '../../widgets/activity_date_picker.dart';
import '../../widgets/daily_task_card.dart';
import '../../widgets/daily_work_progress.dart';
import '../../provider/home_data_provider.dart';
import 'team_progress_view.dart';
import '../../widgets/loading_status.dart';

class DailyWorkPage extends StatelessWidget {
  const DailyWorkPage({
    super.key,
    this.team = false,
    this.myWork = false,
    this.departmentId,
  });
  final bool team;
  final bool myWork;
  final String? departmentId;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    final workspace = session.workspace;
    final access = session.access;
    final uid = session.userId;
    final personal = uid == null
        ? null
        : _DailyContent(
            key: ValueKey((uid, access)),
            uid: uid,
            departmentId: access?.departmentId,
          );
    final canShowTabs =
        workspace != null &&
        uid != null &&
        access?.head == true &&
        !session.isOwner;
    final ownerOverview = session.isOwner && !myWork;
    final selectedDepartment = ownerOverview ? departmentId : null;
    final page = Scaffold(
      appBar: AppBar(
        title: Text(
          ownerOverview
              ? session.departmentLabels[selectedDepartment]?.name ??
                    'Team progress'
              : 'Today’s Work',
        ),
        actions: [
          if (selectedDepartment != null)
            TextButton(
              onPressed: () => context.go('/today'),
              child: const Text('Overview'),
            ),
          if (session.isOwner && myWork)
            TextButton(
              onPressed: () => context.go('/today'),
              child: const Text('Team progress'),
            ),
        ],
        bottom: canShowTabs
            ? TabBar(
                onTap: myWork
                    ? (index) {
                        if (index == 0) context.go('/today?view=team');
                      }
                    : null,
                tabs: const [
                  Tab(text: 'Team'),
                  Tab(text: 'My Work'),
                ],
              )
            : null,
      ),
      body: session.accessError != null || workspace == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load workspace access.'),
                  if (session.accessError != null)
                    TextButton(
                      onPressed: session.retry,
                      child: const Text('Retry'),
                    ),
                ],
              ),
            )
          : uid == null || access == null
          ? const LoadingStatus('Loading workspace…')
          : session.isUnassigned
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Today’s Work becomes available once you join a department.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ownerOverview
          ? TeamProgressView(
              key: ValueKey(selectedDepartment),
              departmentId: selectedDepartment,
            )
          : canShowTabs
          ? TabBarView(children: [const TeamProgressView(), personal!])
          : personal,
    );
    return canShowTabs
        ? DefaultTabController(
            key: ValueKey((uid, access, team, myWork)),
            length: 2,
            initialIndex: team ? 0 : 1,
            child: page,
          )
        : page;
  }
}

class _DailyContent extends StatefulWidget {
  const _DailyContent({
    super.key,
    required this.uid,
    required this.departmentId,
  });
  final String uid;
  final String? departmentId;
  @override
  State<_DailyContent> createState() => _DailyContentState();
}

class _DailyContentState extends State<_DailyContent>
    with AutomaticKeepAliveClientMixin {
  final _reviewHistory = EmployeeReviewHistory();
  DateTime? _selectedDay;
  Timer? _tick;

  @override
  bool get wantKeepAlive => true;

  DateTime get _today => WorkSchedule.date(WorkSchedule.local(DateTime.now()));

  Future<void> _chooseDate() async {
    final today = _today;
    final result = await showActivityDatePicker(
      context,
      day: _selectedDay ?? today,
      today: today,
    );
    if (!mounted || result == null) return;
    final selected = WorkSchedule.date(result);
    setState(() => _selectedDay = selected == _today ? null : selected);
  }

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final session = context.watch<HomeDataProvider>();
    final now = DateTime.now();
    final today = WorkSchedule.date(WorkSchedule.local(now));
    final day = _selectedDay ?? today;
    if (session.projectsError != null ||
        session.timeError != null ||
        session.completionsError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Could not load your activity.'),
            TextButton(
              onPressed: () {
                session.retry();
                session.retryTime();
                session.retryCompletions();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (session.projectsLoading ||
        session.timeLoading ||
        session.completionsLoading)
      return const LoadingStatus('Loading your tasks…');
    return FutureBuilder<Map<(String, String), EmployeeTaskReview>>(
      key: ValueKey(day),
      future: day == today
          ? null
          : _reviewHistory.load(
              session,
              employeeId: widget.uid,
              day: day,
              departmentId: widget.departmentId,
            ),
      builder: (context, snapshot) =>
          _content(session, day, today, now, snapshot),
    );
  }

  Widget _content(
    HomeDataProvider session,
    DateTime day,
    DateTime today,
    DateTime now,
    AsyncSnapshot<Map<(String, String), EmployeeTaskReview>> reviews,
  ) {
    final viewingToday = day == today;
    final items = dailyTaskActivities(
      projects: session.projects,
      tasksFor: session.tasksFor,
      entries: session.timeEntries,
      userId: widget.uid,
      departmentId: widget.departmentId,
      day: day,
      now: now,
      includeAvailable: viewingToday,
      history: session.taskCompletions,
      reviews: reviews.data ?? const {},
    );
    final completed = items.where((item) => item.completedToday).length;
    final sections = <String, List<DailyTaskActivity>>{
      if (viewingToday) ...{
        'Running': [],
        'In review': [],
        'Overdue': [],
        'Due today': [],
        'Scheduled today': [],
        'Upcoming': [],
        'Today’s activity': [],
      } else
        'Activity': items,
    };
    for (final item in viewingToday ? items : const <DailyTaskActivity>[]) {
      final task = item.task;
      final due = item.dueAt;
      final assigned =
          task != null &&
          task.assignedUserId == widget.uid &&
          task.status != 'Completed';
      final section = item.running
          ? 'Running'
          : assigned && task.review?.pending == true
          ? 'In review'
          : !assigned || due == null
          ? 'Today’s activity'
          : !now.isBefore(due)
          ? 'Overdue'
          : WorkSchedule.date(WorkSchedule.local(due)) == today
          ? 'Due today'
          : WorkSchedule.date(WorkSchedule.local(task.startDate)).isAfter(today)
          ? 'Upcoming'
          : 'Scheduled today';
      sections[section]!.add(item);
    }
    for (final group in sections.values) {
      group.sort((a, b) {
        if (a.dueAt != null && b.dueAt != null) {
          final dueOrder = a.dueAt!.compareTo(b.dueAt!);
          if (dueOrder != 0) return dueOrder;
        }
        return a.title.compareTo(b.title);
      });
    }
    Widget taskCard(DailyTaskActivity item, {bool upcoming = false}) =>
        DailyTaskCard(
          key: ValueKey((item.projectId, item.taskId)),
          activity: item,
          day: day,
          allowActions: viewingToday && !upcoming,
          showDue: viewingToday,
        );
    final ownEntries = session.timeEntries
        .where((entry) => entry.employeeId == widget.uid)
        .toList();
    final workingTime = TaskTimeEntry.totalWorkingTime(
      ownEntries,
      day: day,
      now: now,
    );
    final tracking =
        viewingToday && ownEntries.any((entry) => entry.endedAt == null);
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            key: const ValueKey('personal-work-scroll'),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              DailyWorkProgress(
                key: ValueKey((widget.uid, WorkSchedule.date(day))),
                userId: widget.uid,
                day: day,
                workingTime: workingTime,
                completedTasks: completed,
                celebrate: viewingToday,
                dateSelector: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _chooseDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text(
                        MaterialLocalizations.of(context).formatFullDate(day),
                      ),
                    ),
                    if (!viewingToday)
                      TextButton(
                        onPressed: () => setState(() => _selectedDay = null),
                        child: const Text('Today'),
                      ),
                  ],
                ),
                timerStatus: tracking
                    ? (WorkSchedule.isWorking(now)
                          ? 'Running'
                          : 'Outside working hours')
                    : null,
              ),
              const SizedBox(height: 20),
              if (reviews.connectionState == ConnectionState.waiting)
                const LoadingStatus('Loading review history…', compact: true)
              else if (reviews.hasError)
                TextButton(
                  onPressed: () => setState(_reviewHistory.invalidate),
                  child: const Text('Retry loading review history'),
                )
              else if (items.isEmpty)
                Text(
                  viewingToday
                      ? 'No tasks for today.'
                      : 'No activity for this day.',
                ),
              for (final section in sections.entries)
                if (section.value.isNotEmpty) ...[
                  if (section.key == 'Upcoming')
                    ExpansionTile(
                      title: Text('Upcoming (${section.value.length})'),
                      tilePadding: EdgeInsets.zero,
                      children: [
                        for (final item in section.value)
                          taskCard(item, upcoming: true),
                      ],
                    )
                  else ...[
                    Text(
                      section.key,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    for (final item in section.value) taskCard(item),
                  ],
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
