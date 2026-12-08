import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/daily_team_report.dart';
import '../../models/user_model.dart';
import '../../models/work_schedule.dart';
import '../../provider/home_data_provider.dart';
import '../../widgets/activity_date_picker.dart';
import '../../widgets/user_avatar.dart';
import '../../widgets/loading_status.dart';
import 'employee_daily_work_page.dart';

class TeamProgressView extends StatefulWidget {
  const TeamProgressView({super.key, this.departmentId}) : _sharedDay = null;

  const TeamProgressView._department(this.departmentId, this._sharedDay);

  final String? departmentId;
  final ValueNotifier<DateTime?>? _sharedDay;

  @override
  State<TeamProgressView> createState() => _TeamProgressViewState();
}

class _TeamProgressViewState extends State<TeamProgressView>
    with AutomaticKeepAliveClientMixin {
  late final ValueNotifier<DateTime?> _selectedDay;
  final _search = TextEditingController();
  Timer? _tick;

  @override
  bool get wantKeepAlive => true;

  DateTime get _today => WorkSchedule.date(WorkSchedule.local(DateTime.now()));
  DateTime get _day => _selectedDay.value ?? _today;

  @override
  void initState() {
    super.initState();
    _selectedDay = widget._sharedDay ?? ValueNotifier<DateTime?>(null);
    _selectedDay.addListener(_refresh);
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _tick?.cancel();
    _search.dispose();
    _selectedDay.removeListener(_refresh);
    if (widget._sharedDay == null) _selectedDay.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final result = await showActivityDatePicker(
      context,
      day: _day,
      today: _today,
    );
    if (result == null || !mounted) return;
    final selected = WorkSchedule.date(result);
    _selectedDay.value = selected == _today ? null : selected;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final session = context.watch<HomeDataProvider>();
    final departmentId =
        widget.departmentId ?? (session.isOwner ? null : session.departmentId);
    if (!session.isOwner &&
        (session.access?.head != true ||
            departmentId == null ||
            departmentId != session.departmentId)) {
      return const Center(
        child: Text('Team progress is available to managers.'),
      );
    }
    if (session.projectsError != null ||
        session.usersError != null ||
        session.departmentsError != null ||
        session.timeError != null ||
        session.completionsError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Could not load team activity.'),
            TextButton(
              onPressed: () {
                session.retry();
                session.retryDepartments();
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
        session.usersLoading ||
        session.departmentsLoading ||
        session.timeLoading ||
        session.completionsLoading) {
      return const LoadingStatus('Loading team progress…');
    }
    final now = DateTime.now();
    final report = DailyTeamReport(
      projects: session.projects,
      tasksFor: session.tasksFor,
      entries: session.timeEntries,
      history: session.taskCompletions,
      day: _day,
      now: now,
      ownerId: session.access?.ownerUid,
    );
    final departments = session.departmentLabels.entries.toList()
      ..sort((a, b) => a.value.name.compareTo(b.value.name));
    final totals = departmentId == null
        ? DayTotals()
        : report.department(departmentId);
    if (departmentId == null) {
      for (final department in departments) {
        totals.add(report.department(department.key));
      }
    }
    final label = session.departmentLabels[departmentId];
    final progress = departmentId == null
        ? report.projectsTotal
        : report.projectsForDepartment(departmentId);
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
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
                                .formatMediumDate(_day),
                          ),
                        ),
                        if (_selectedDay.value != null)
                          TextButton(
                            onPressed: () => _selectedDay.value = null,
                            child: const Text('Today'),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: _ProjectCompletionRing(progress: progress)),
                ],
              ),
              const SizedBox(height: 12),
              _Summary(totals: totals),
              if (_selectedDay.value != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Due tasks use the current schedule.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 18),
              _employeeSearch(session, departmentId),
              const SizedBox(height: 18),
              if (departmentId == null) ...[
                Text(
                  'Departments',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                if (departments.isEmpty)
                  const Text('No departments assigned yet.'),
                for (final department in departments)
                  _DepartmentCard(
                    name: department.value.name,
                    totals: report.department(department.key),
                    memberCount: session.users
                        .where(
                          (user) =>
                              user.departmentId == department.key &&
                              user.id != session.access?.ownerUid,
                        )
                        .length,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => Scaffold(
                          appBar: AppBar(title: Text(department.value.name)),
                          body: TeamProgressView._department(
                            department.key,
                            _selectedDay,
                          ),
                        ),
                      ),
                    ),
                  ),
              ] else if (label == null)
                const Text('This department is no longer available.')
              else ...[
                if (widget.departmentId == null)
                  Text(
                    label.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ..._members(session, report, departmentId, label.headUid),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _employeeSearch(HomeDataProvider session, String? departmentId) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: 'Search by name or email',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _search.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close),
                  ),
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (_search.text.trim().isNotEmpty)
          ..._searchResults(session, departmentId),
      ],
    );
  }

  List<Widget> _searchResults(HomeDataProvider session, String? departmentId) {
    final terms = _search.text.trim().toLowerCase().split(RegExp(r'\s+'));
    final matches =
        session.users.where((user) {
          if (departmentId != null && user.departmentId != departmentId)
            return false;
          final name = user.name.toLowerCase();
          final email = user.email.toLowerCase();
          return terms.every(
            (term) => name.contains(term) || email.contains(term),
          );
        }).toList()..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
    return [
      const SizedBox(height: 8),
      if (matches.isEmpty) const Text('No employees match your search.'),
      for (final user in matches.take(8))
        _employeeResult(session, user, departmentId),
      if (matches.length > 8) const Text('Type more to narrow the results.'),
    ];
  }

  Widget _employeeResult(
    HomeDataProvider session,
    UserModel user,
    String? departmentId,
  ) {
    final department = session.departmentNameFor(user);
    final subtitle = [
      if (department != null) department,
      if (user.email.isNotEmpty) user.email,
    ].join('\n');
    return Card(
      child: ListTile(
        leading: UserAvatar.forUser(user, radius: 17),
        title: Text(user.name),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _openEmployee(user.id, departmentId),
      ),
    );
  }

  void _openEmployee(
    String employeeId,
    String? departmentId, {
    bool includeDueTasks = false,
  }) {
    FocusScope.of(context).unfocus();
    final day = _day;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EmployeeDailyWorkPage(
          employeeId: employeeId,
          departmentId: departmentId,
          day: day,
          includeDueTasks: includeDueTasks,
        ),
      ),
    );
  }

  List<Widget> _members(
    HomeDataProvider session,
    DailyTeamReport report,
    String departmentId,
    String? headId,
  ) {
    final totals = report.members(departmentId);
    final ids = {
      for (final user in session.users)
        if (user.departmentId == departmentId) user.id,
      ...totals.keys,
    }..remove(session.access?.ownerUid);
    final people = ids.toList()
      ..sort((a, b) {
        if (a == b) return 0;
        if (a == headId) return -1;
        if (b == headId) return 1;
        return (session.userById(a)?.name ?? a).compareTo(
          session.userById(b)?.name ?? b,
        );
      });
    return [
      if (people.isEmpty) const Text('No members assigned.'),
      for (final id in people)
        Card(
          child: ListTile(
            leading: _memberAvatar(session, id),
            title: Text(session.userById(id)?.name ?? 'Former member'),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (id == headId) const Text('Department Head'),
                _DueBar(totals: totals[id] ?? DayTotals()),
                if (totals[id] case final data? when data.hasActivity)
                  Text(
                    '${data.completed} completed · ${WorkSchedule.format(data.tracked)} tracked',
                  ),
              ],
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openEmployee(id, departmentId, includeDueTasks: true),
          ),
        ),
    ];
  }

  Widget _memberAvatar(HomeDataProvider session, String id) {
    final user = session.userById(id);
    return user == null
        ? const Icon(Icons.person_outline)
        : UserAvatar.forUser(user, radius: 18);
  }
}

class _ProjectCompletionRing extends StatelessWidget {
  const _ProjectCompletionRing({required this.progress});

  final DailyProjectProgress progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = progress.total;
    final finished = progress.finished;
    final fraction = total == 0 ? 0.0 : finished / total;
    final percent = total == 0 ? 0 : finished * 100 ~/ total;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 68,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ExcludeSemantics(
                child: CircularProgressIndicator(
                  value: fraction,
                  strokeWidth: 6,
                  strokeCap: StrokeCap.round,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
              Center(
                child: Text(
                  total == 0 ? '—' : '$percent%',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          total == 0
              ? 'No projects for this day'
              : '$finished of $total projects finished',
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.totals});

  final DayTotals totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 24,
          runSpacing: 12,
          children: [
            for (final (label, value) in [
              ('Completed', '${totals.completed}'),
              ('Overdue', '${totals.overdue}'),
              ('Tracked time', WorkSchedule.format(totals.tracked)),
            ])
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: theme.textTheme.titleLarge),
                  Text(label, style: theme.textTheme.bodySmall),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _DepartmentCard extends StatelessWidget {
  const _DepartmentCard({
    required this.name,
    required this.totals,
    required this.memberCount,
    required this.onTap,
  });

  final String name;
  final DayTotals totals;
  final int memberCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roster = memberCount == 0
        ? 'No members assigned'
        : memberCount == 1
        ? '1 member'
        : '$memberCount members';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(name, style: theme.textTheme.titleMedium),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              Text(
                !totals.hasActivity && memberCount > 0
                    ? '$roster · No activity recorded'
                    : roster,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              _DueBar(totals: totals),
              if (totals.hasActivity)
                Text(
                  '${totals.completed} completed · ${WorkSchedule.format(totals.tracked)} tracked',
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DueBar extends StatelessWidget {
  const _DueBar({required this.totals});

  final DayTotals totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (totals.due == 0)
      return Text('No tasks due', style: theme.textTheme.bodySmall);
    final label = '${totals.doneDue} of ${totals.due} due tasks done';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: totals.doneDue / totals.due,
            minHeight: 8,
            borderRadius: BorderRadius.circular(6),
            backgroundColor: theme.colorScheme.outlineVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
