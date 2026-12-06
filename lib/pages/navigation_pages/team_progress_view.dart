import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/daily_task_activity.dart';
import '../../models/work_schedule.dart';
import '../../provider/home_data_provider.dart';
import '../../widgets/daily_task_card.dart';
import '../../widgets/tracked_work_time.dart';
import '../../widgets/user_avatar.dart';

class TeamProgressView extends StatefulWidget {
  const TeamProgressView({super.key, this.departmentId, this.initialDay});
  final String? departmentId;
  final DateTime? initialDay;
  @override
  State<TeamProgressView> createState() => _TeamProgressViewState();
}

class _TeamProgressViewState extends State<TeamProgressView> {
  DateTime? _selectedDay;
  Timer? _tick;
  DateTime get _day => _selectedDay ?? WorkSchedule.local(DateTime.now());
  @override
  void initState() {
    super.initState();
    final initial = widget.initialDay;
    if (initial != null &&
        WorkSchedule.date(initial) != WorkSchedule.date(_day))
      _selectedDay = initial;
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final now = WorkSchedule.local(DateTime.now());
    final result = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (result != null && mounted)
      setState(
        () => _selectedDay = WorkSchedule.date(result) == WorkSchedule.date(now)
            ? null
            : result,
      );
  }

  List<DailyTaskActivity> _activity(
    HomeDataProvider session,
    String userId,
    String departmentId,
  ) => dailyTaskActivities(
    projects: session.projects,
    tasksFor: session.tasksFor,
    entries: session.timeEntries,
    userId: userId,
    departmentId: departmentId,
    day: _day,
    now: DateTime.now(),
  );

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    final departmentId =
        widget.departmentId ?? (session.isOwner ? null : session.departmentId);
    if (!session.isOwner &&
        (departmentId == null || departmentId != session.departmentId)) {
      return const Center(
        child: Text('This department is not available to your account.'),
      );
    }
    final error =
        session.projectsError ??
        session.usersError ??
        session.departmentsError ??
        session.timeError;
    final loading =
        session.projectsLoading ||
        session.usersLoading ||
        session.departmentsLoading ||
        session.timeLoading;
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Text(
                departmentId == null
                    ? 'Progress by department'
                    : 'Department progress',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text('Daily tasks and working time.'),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _chooseDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text(
                      MaterialLocalizations.of(context).formatMediumDate(_day),
                    ),
                  ),
                  if (_selectedDay != null)
                    TextButton(
                      onPressed: () => setState(() => _selectedDay = null),
                      child: const Text('Today'),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (error != null) ...[
                const Text('Could not load team activity.'),
                TextButton(
                  onPressed: () {
                    session.retry();
                    session.retryDepartments();
                    session.retryTime();
                  },
                  child: const Text('Retry'),
                ),
              ] else if (loading)
                const Center(child: CircularProgressIndicator())
              else
                ..._content(session, departmentId),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(HomeDataProvider session, String? departmentId) {
    if (departmentId == null) {
      final departments = session.departmentLabels.entries.toList()
        ..sort((a, b) => a.value.name.compareTo(b.value.name));
      return [
        if (departments.isEmpty)
          const Text(
            'No departments yet. Create a department to track team activity.',
          ),
        for (final department in departments)
          Builder(
            builder: (context) {
              final people = session.users
                  .where(
                    (user) =>
                        user.id != session.access?.ownerUid &&
                        (user.departmentId == department.key ||
                            _activity(
                              session,
                              user.id,
                              department.key,
                            ).isNotEmpty),
                  )
                  .toList();
              final activities = [
                for (final user in people)
                  ..._activity(session, user.id, department.key),
              ];
              final activePeople = people
                  .where(
                    (user) =>
                        _activity(session, user.id, department.key).isNotEmpty,
                  )
                  .length;
              return Card(
                child: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: Text(department.value.name)),
                        body: TeamProgressView(
                          departmentId: department.key,
                          initialDay: _day,
                        ),
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          department.value.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Department head · ${session.userById(department.value.headUid)?.name ?? 'Not assigned'}',
                        ),
                        Text(
                          '$activePeople/${people.length} employees with activity',
                        ),
                        Text(
                          '${activities.where((item) => item.completedToday).length} tasks completed',
                        ),
                        TrackedWorkTime.department(
                          departmentId: department.key,
                          day: _day,
                        ),
                        const SizedBox(height: 8),
                        const Text('View head & team members →'),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ];
    }
    final department = session.departmentLabels[departmentId];
    if (department == null)
      return [const Text('This department is no longer available.')];
    // Include former members when their persisted sessions belong to this
    // department. This preserves time attribution after a transfer.
    final ids = session.timeEntries
        .where((entry) => entry.departmentId == departmentId)
        .map((entry) => entry.employeeId)
        .toSet();
    final people = session.users
        .where(
          (user) =>
              user.id != session.access?.ownerUid &&
              (user.departmentId == departmentId ||
                  (ids.contains(user.id) &&
                      _activity(session, user.id, departmentId).isNotEmpty)),
        )
        .toList();
    people.sort(
      (a, b) => a.id == department.headUid
          ? -1
          : b.id == department.headUid
          ? 1
          : a.name.compareTo(b.name),
    );
    return [
      TrackedWorkTime.department(departmentId: departmentId, day: _day),
      const SizedBox(height: 16),
      Text(
        'Head & team members',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      if (people.isEmpty)
        const Text('No employees assigned to this department.'),
      for (final user in people)
        Builder(
          builder: (context) {
            final items = _activity(session, user.id, departmentId);
            return Card(
              child: ExpansionTile(
                key: PageStorageKey((
                  user.id,
                  departmentId,
                  WorkSchedule.date(_day),
                )),
                leading: UserAvatar.forUser(user, radius: 18),
                title: Text(user.name),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.id == department.headUid
                          ? 'Department Head'
                          : 'Member',
                    ),
                    Text(
                      items.isEmpty
                          ? 'No task activity on this day'
                          : '${items.where((item) => item.completedToday).length} completed · ${items.length} worked on',
                    ),
                    TrackedWorkTime.day(
                      userId: user.id,
                      day: _day,
                      departmentId: departmentId,
                    ),
                  ],
                ),
                childrenPadding: const EdgeInsets.all(12),
                children: [
                  for (final item in items)
                    DailyTaskCard(activity: item, day: _day),
                ],
              ),
            );
          },
        ),
    ];
  }
}
