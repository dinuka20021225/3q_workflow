import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../constants/app_colors.dart';
import '../../widgets/focus_panel.dart';
import '../../provider/home_data_provider.dart';
import '../../services/daily_work_service.dart';
import '../../widgets/user_avatar.dart';

class DailyWorkPage extends StatelessWidget {
  const DailyWorkPage({super.key, this.team = false});
  final bool team;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    final workspace = session.workspace;
    final access = session.access;
    final uid = session.userId;
    final showTeam = team || session.isOwner;
    return Scaffold(
      appBar: AppBar(
        title: Text(showTeam ? 'Team progress' : 'Today’s Work'),
        actions: [
          if (!showTeam && session.departmentId != null)
            IconButton(
              onPressed: () => context.push('/team-today'),
              tooltip: 'Department time charts',
              icon: const Icon(Icons.groups_outlined),
            ),
        ],
      ),
      body: workspace == null || uid == null || access == null
          ? Center(
              child: Text(
                session.accessError == null
                    ? 'Loading workspace…'
                    : 'Could not load workspace access.',
              ),
            )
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
          : _DailyContent(
              key: ValueKey((uid, access, showTeam)),
              service: DailyWorkService(workspace.db),
              uid: uid,
              departmentId: access.departmentId,
              allDepartments: access.owner,
              team: showTeam,
            ),
    );
  }
}

class _DailyContent extends StatefulWidget {
  const _DailyContent({
    super.key,
    required this.service,
    required this.uid,
    required this.departmentId,
    required this.allDepartments,
    required this.team,
  });

  final DailyWorkService service;
  final String uid;
  final String? departmentId;
  final bool allDepartments;
  final bool team;

  @override
  State<_DailyContent> createState() => _DailyContentState();
}

class _DailyContentState extends State<_DailyContent> {
  late DateTime _day;
  DateTime? _selectedDate;
  late String _key;
  Stream<DailyWork>? _mine;
  Stream<Map<String, DailyWork>>? _team;
  Timer? _midnight;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadDay();
  }

  void _loadDay() {
    final today = DailyWork.today(DateTime.now());
    _day = _selectedDate ?? today;
    _key = DailyWork.dayKey(_day);
    if (widget.team) {
      _team = widget.service.watchTeam(
        _key,
        departmentId: widget.allDepartments ? null : widget.departmentId,
      );
    } else {
      _mine = widget.service.watch(_key, widget.uid);
    }
    _midnight?.cancel();
    final tomorrow = DateTime.utc(today.year, today.month, today.day + 1);
    _midnight = Timer(tomorrow.difference(today), () => setState(_loadDay));
  }

  @override
  void dispose() {
    _midnight?.cancel();
    super.dispose();
  }

  Future<void> _change(DailyWork Function(DailyWork) change) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.service.change(
        _key,
        widget.uid,
        widget.departmentId,
        change,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StateError
                  ? error.message.toString()
                  : 'Could not save your plan. Try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _add(DailyWork work) async {
    final session = context.read<HomeDataProvider>();
    final suggestions = {
      for (final project in session.projects)
        for (final task in session.tasksFor(project.id))
          if (task.assignedUserId == widget.uid && task.status != 'Completed')
            '${project.projectName} · ${task.title}',
    }.where((title) => title.length <= 140 && !work.items.contains(title));
    final selected = await showDialog<String>(
      context: context,
      builder: (_) => _AddWorkDialog(suggestions: suggestions.toList()),
    );
    if (!mounted || selected == null) return;
    await _change((current) {
      if (current.items.contains(selected))
        throw StateError('This item is already in your plan.');
      if (current.items.length >= DailyWork.maxItems)
        throw StateError(
          'Your plan can have up to ${DailyWork.maxItems} items.',
        );
      return DailyWork(items: [...current.items, selected], done: current.done);
    });
  }

  Future<void> _chooseDate() async {
    final today = DailyWork.today(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime(today.year, today.month, today.day),
    );
    if (mounted && selected != null) {
      setState(() {
        _selectedDate = DailyWork.dayKey(selected) == DailyWork.dayKey(today)
            ? null
            : selected;
        _loadDay();
      });
    }
  }

  Future<void> _deleteChart({String? employeeId}) async {
    final day = _key;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          employeeId == null ? 'Delete draft?' : 'Delete submitted time chart?',
        ),
        content: const Text(
          'This removes the time chart for the selected day.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _saving) return;
    setState(() => _saving = true);
    try {
      if (employeeId == null) {
        await widget.service.deleteDraft(day, widget.uid);
      } else {
        await widget.service.deleteSubmitted(day, employeeId);
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete the time chart.')),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _rename(String item) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (_) => _AddWorkDialog(suggestions: const [], initialTitle: item),
    );
    if (!mounted || selected == null || selected == item) return;
    await _change((work) {
      if (!work.items.contains(item)) return work;
      if (work.items.contains(selected))
        throw StateError('This item is already in your plan.');
      return DailyWork(
        items: [
          for (final title in work.items) title == item ? selected : title,
        ],
        done: {for (final title in work.done) title == item ? selected : title},
      );
    });
  }

  Future<void> _submit() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Submit your day?'),
        content: const Text('Your checklist will be locked after submitting.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Submit Day'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _change(
      (work) => DailyWork(items: work.items, done: work.done, submitted: true),
    );
  }

  Widget _frame(BuildContext context, List<Widget> children) => SafeArea(
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Text(
              MaterialLocalizations.of(context).formatFullDate(_day),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    if (widget.team) {
      return StreamBuilder<Map<String, DailyWork>>(
        key: ValueKey(_key),
        stream: _team,
        builder: (context, snapshot) {
          if (snapshot.hasError || session.usersError != null) {
            return const Center(child: Text('Could not load team progress.'));
          }
          if (!snapshot.hasData || session.usersLoading)
            return const Center(child: CircularProgressIndicator());
          final charts = snapshot.data!;
          final people =
              session.users
                  .where(
                    (user) =>
                        user.id != session.access?.ownerUid &&
                        (widget.allDepartments
                            ? user.departmentId != null ||
                                  charts.containsKey(user.id)
                            : charts.containsKey(user.id)),
                  )
                  .toList()
                ..sort((a, b) => a.name.compareTo(b.name));
          return _frame(context, [
            OutlinedButton.icon(
              onPressed: _chooseDate,
              icon: const Icon(Icons.calendar_today_outlined),
              label: const Text('Choose date'),
            ),
            const SizedBox(height: 8),
            if (people.isEmpty)
              Text(
                widget.allDepartments
                    ? 'No employees to show.'
                    : 'No submitted time charts for this date.',
              ),
            for (final user in people)
              Card(
                child: ExpansionTile(
                  leading: UserAvatar.forUser(user, radius: 16),
                  title: Text(user.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.allDepartments &&
                          session.departmentNameFor(user) != null)
                        Text(session.departmentNameFor(user)!),
                      _Progress(work: charts[user.id] ?? const DailyWork()),
                    ],
                  ),
                  children: [
                    for (final item
                        in charts[user.id]?.items ?? const <String>[])
                      ListTile(
                        dense: true,
                        leading: Icon(
                          charts[user.id]!.done.contains(item)
                              ? Icons.check_circle_outline
                              : Icons.circle_outlined,
                        ),
                        title: Text(item),
                      ),
                    if (widget.allDepartments &&
                        charts[user.id]?.submitted == true)
                      TextButton.icon(
                        onPressed: _saving
                            ? null
                            : () => _deleteChart(employeeId: user.id),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete time chart'),
                      ),
                  ],
                ),
              ),
          ]);
        },
      );
    }
    return StreamBuilder<DailyWork>(
      key: ValueKey(_key),
      stream: _mine,
      builder: (context, snapshot) {
        if (snapshot.hasError)
          return const Center(
            child: Text(
              'Could not load your plan. Reopen Today’s Work to retry.',
            ),
          );
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        final work = snapshot.data!;
        final editable = !_saving && !work.submitted;
        return _frame(context, [
          FocusPanel(
            icon: Icons.track_changes_rounded,
            title: work.summary,
            description: work.submitted ? 'Submitted' : null,
            child: work.items.isEmpty
                ? null
                : TweenAnimationBuilder<double>(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 320),
                    tween: Tween(end: work.progress),
                    builder: (context, progress, _) => LinearProgressIndicator(
                      value: progress,
                      color: AppColors.mint,
                      backgroundColor: const Color(0x44FFFFFF),
                      borderRadius: BorderRadius.circular(8),
                      minHeight: 8,
                    ),
                  ),
          ),
          const SizedBox(height: 20),
          if (work.items.isEmpty)
            const Text(
              'Add what you plan to finish today. Tick each item as you complete it.',
            ),
          if (!work.submitted) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add work'),
              onPressed: editable && work.items.length < DailyWork.maxItems
                  ? () => _add(work)
                  : null,
            ),
          ],
          for (final item in work.items)
            Card(
              child: ListTile(
                leading: Checkbox(
                  value: work.done.contains(item),
                  onChanged: editable
                      ? (checked) => _change((current) {
                          final done = {...current.done};
                          if (current.items.contains(item) && checked == true) {
                            done.add(item);
                          } else {
                            done.remove(item);
                          }
                          return DailyWork(items: current.items, done: done);
                        })
                      : null,
                  semanticLabel: 'Mark $item complete',
                ),
                title: Text(item),
                onTap: editable ? () => _rename(item) : null,
                trailing: work.submitted
                    ? null
                    : IconButton(
                        tooltip: 'Remove work item',
                        onPressed: editable
                            ? () => _change(
                                (current) => DailyWork(
                                  items: current.items
                                      .where((title) => title != item)
                                      .toList(),
                                  done: {...current.done}..remove(item),
                                ),
                              )
                            : null,
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
          if (!work.submitted) ...[
            if (work.items.isNotEmpty)
              FilledButton(
                onPressed: editable ? _submit : null,
                child: const Text('Submit Day'),
              ),
            if (work.items.isNotEmpty)
              TextButton(
                onPressed: editable ? () => _deleteChart() : null,
                child: const Text('Delete draft'),
              ),
          ],
        ]);
      },
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.work});
  final DailyWork work;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(work.summary, style: Theme.of(context).textTheme.titleMedium),
      if (work.items.isNotEmpty) ...[
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: work.progress,
          minHeight: 7,
          borderRadius: BorderRadius.circular(8),
        ),
        const SizedBox(height: 6),
        Text(work.submitted ? 'Submitted' : 'In progress'),
      ],
    ],
  );
}

class _AddWorkDialog extends StatefulWidget {
  const _AddWorkDialog({required this.suggestions, this.initialTitle});
  final String? initialTitle;
  final List<String> suggestions;

  @override
  State<_AddWorkDialog> createState() => _AddWorkDialogState();
}

class _AddWorkDialogState extends State<_AddWorkDialog> {
  late final _controller = TextEditingController(text: widget.initialTitle);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initialTitle == null ? 'Add work' : 'Edit work'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          maxLength: 140,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'What will you finish today?',
          ),
        ),
        if (widget.suggestions.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Assigned to you',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          for (final title in widget.suggestions)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(title),
              trailing: const Icon(Icons.add),
              onTap: () => Navigator.pop(context, title),
            ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _controller.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _controller.text.trim()),
        child: Text(widget.initialTitle == null ? 'Add' : 'Save'),
      ),
    ],
  );
}
