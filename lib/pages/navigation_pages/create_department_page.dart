import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/user_model.dart';
import '../../provider/home_data_provider.dart';
import '../../widgets/user_avatar.dart';
import '../../widgets/loading_status.dart';

class CreateDepartmentPage extends StatefulWidget {
  const CreateDepartmentPage({super.key});

  @override
  State<CreateDepartmentPage> createState() => _CreateDepartmentPageState();
}

class _CreateDepartmentPageState extends State<CreateDepartmentPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _memberIds = <String>{};
  final _savedIds = <String>{};
  String? _departmentId;
  String? _headId;
  bool _saving = false;
  String? _error;

  Future<void> _choosePeople({required bool forHead}) async {
    final session = context.read<HomeDataProvider>();
    FocusManager.instance.primaryFocus?.unfocus();
    final selected = forHead ? {?_headId} : _memberIds;
    final candidates = session.users.where((user) {
      return user.id != session.access?.ownerUid &&
          !_savedIds.contains(user.id) &&
          (forHead || user.id != _headId) &&
          (user.departmentId == null || selected.contains(user.id));
    }).toList()..sort((a, b) => a.name.compareTo(b.name));
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (_) => _PeoplePicker(
        people: candidates,
        selected: forHead
            ? selected
            : {
                for (final user in candidates)
                  if (selected.contains(user.id)) user.id,
              },
        forHead: forHead,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (forHead) {
        _headId = result.firstOrNull;
        _memberIds.remove(_headId);
      } else {
        _memberIds.removeWhere((uid) => !_savedIds.contains(uid));
        _memberIds.addAll(result);
      }
    });
  }

  void _finish(String id) {
    if (context.canPop()) {
      context.pop(id);
    } else {
      context.go('/departments');
    }
  }

  Future<void> _save() async {
    final session = context.read<HomeDataProvider>();
    final workspace = session.workspace;
    if (_saving ||
        !session.isOwner ||
        workspace == null ||
        _form.currentState?.validate() != true) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final id = _departmentId ??= await workspace.createDepartment(_name.text);
      final pending = {..._memberIds, ?_headId}.difference(_savedIds);
      final failed = <String>[];
      await Future.wait(
        pending.map((uid) async {
          try {
            await workspace.assignEmployee(id, uid, asHead: uid == _headId);
            _savedIds.add(uid);
          } catch (_) {
            failed.add(session.userById(uid)?.name ?? 'an employee');
          }
        }),
      );
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (failed.isEmpty) {
        _finish(id);
      } else {
        failed.sort();
        setState(() {
          _error =
              'Department created. Could not assign ${failed.join(', ')}. Check the selection and try again.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not create the department. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Create department')),
        body:
            session.access == null &&
                session.accessError == null &&
                session.workspace != null
            ? const LoadingStatus('Loading workspace access…')
            : session.accessError != null
            ? const Center(child: Text('Could not load workspace access.'))
            : !session.isOwner
            ? const Center(
                child: Text('Only the workspace owner can create departments.'),
              )
            : _buildForm(session),
      ),
    );
  }

  Widget _buildForm(HomeDataProvider session) {
    final theme = Theme.of(context);
    final memberNames = _memberIds
        .map((id) => session.userById(id)?.name)
        .nonNulls
        .join(', ');
    final heading = session.userById(_headId);
    final canChoose =
        !_saving && !session.usersLoading && session.usersError == null;
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                TextFormField(
                  controller: _name,
                  enabled: !_saving && _departmentId == null,
                  decoration: const InputDecoration(
                    labelText: 'Department name',
                  ),
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a department name'
                      : null,
                ),
                const SizedBox(height: 24),
                Text('Team', style: theme.textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(
                  'You can also add people later.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        onTap: canChoose && !_savedIds.contains(_headId)
                            ? () => _choosePeople(forHead: true)
                            : null,
                        leading: heading == null
                            ? const Icon(Icons.badge_outlined)
                            : UserAvatar.forUser(heading, radius: 16),
                        title: const Text('Department head'),
                        subtitle: Text(heading?.name ?? 'Choose head'),
                        trailing: _savedIds.contains(_headId)
                            ? const Icon(Icons.check)
                            : const Icon(Icons.chevron_right),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        onTap: canChoose
                            ? () => _choosePeople(forHead: false)
                            : null,
                        leading: const Icon(Icons.groups_outlined),
                        title: Text(
                          _memberIds.isEmpty
                              ? 'Members'
                              : 'Members (${_memberIds.length})',
                        ),
                        subtitle: Text(
                          memberNames.isEmpty ? 'Choose members' : memberNames,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ),
                if (session.usersLoading)
                  const LoadingStatus('Loading employees…', compact: true),
                if (session.usersError != null)
                  TextButton(
                    onPressed: session.retry,
                    child: const Text('Retry loading employees'),
                  ),
                if (_error case final error?) ...[
                  const SizedBox(height: 12),
                  Text(error, style: TextStyle(color: theme.colorScheme.error)),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const LoadingStatus('Saving department…', compact: true)
                      : Text(
                          _departmentId == null
                              ? 'Create department'
                              : 'Retry assignments',
                        ),
                ),
                if (_departmentId case final id?)
                  TextButton(
                    onPressed: _saving ? null : () => _finish(id),
                    child: const Text('Finish later'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PeoplePicker extends StatefulWidget {
  const _PeoplePicker({
    required this.people,
    required this.selected,
    required this.forHead,
  });

  final List<UserModel> people;
  final Set<String> selected;
  final bool forHead;

  @override
  State<_PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends State<_PeoplePicker> {
  late final _selected = widget.selected.toSet();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.forHead ? 'Choose department head' : 'Choose members'),
      scrollable: true,
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.people.isEmpty)
              const Text('There are no unassigned employees available.'),
            for (final person in widget.people)
              if (widget.forHead)
                ListTile(
                  leading: UserAvatar.forUser(person, radius: 16),
                  title: Text(person.name),
                  subtitle: Text(person.email),
                  trailing: _selected.contains(person.id)
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => Navigator.pop(context, {person.id}),
                )
              else
                CheckboxListTile(
                  value: _selected.contains(person.id),
                  title: Text(person.name),
                  subtitle: Text(person.email),
                  secondary: UserAvatar.forUser(person, radius: 16),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      _selected.add(person.id);
                    } else {
                      _selected.remove(person.id);
                    }
                  }),
                ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        if (widget.forHead && _selected.isNotEmpty)
          TextButton(
            onPressed: () => Navigator.pop(context, <String>{}),
            child: const Text('Clear head'),
          ),
        if (!widget.forHead)
          FilledButton(
            onPressed: () => Navigator.pop(context, _selected),
            child: const Text('Done'),
          ),
      ],
    );
  }
}
