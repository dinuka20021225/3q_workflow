import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../provider/home_data_provider.dart';
import '../../services/workspace_service.dart';
import '../../widgets/department_setup_prompt.dart';
import '../../widgets/loading_status.dart';
import '../../widgets/pending_confirmation.dart';
import '../../widgets/user_avatar.dart';

class DepartmentsPage extends StatefulWidget {
  const DepartmentsPage({super.key});
  @override
  State<DepartmentsPage> createState() => _DepartmentsPageState();
}

class _DepartmentsPageState extends State<DepartmentsPage> {
  late final service = context.read<HomeDataProvider>().workspace!;
  String? _pendingMessage;
  bool get busy => _pendingMessage != null;

  void _createDepartment() => context.push<String>('/departments/new');

  Future<void> _run(String message, Future<void> Function() action) async {
    if (busy) return;
    setState(() => _pendingMessage = message);
    try {
      await action();
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => _pendingMessage = null);
    }
  }

  Future<void> _renameDepartment(String id, String name) async {
    if (busy) return;
    var value = name;
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('Edit department'),
        content: TextFormField(
          initialValue: name,
          onChanged: (text) => value = text,
          decoration: const InputDecoration(labelText: 'Department name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (value.trim().isNotEmpty) Navigator.pop(dialog, value.trim());
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result != null && mounted) {
      await _run(
        'Renaming department…',
        () => service.renameDepartment(id, result),
      );
    }
  }

  Future<void> _delete(String id, String name) async {
    if (busy) return;
    await confirmDeletion(
      context,
      title: 'Delete $name?',
      description: 'Only empty departments can be deleted.',
      pendingMessage: 'Deleting department…',
      errorMessage: 'Could not delete this department. Check that it is empty and try again.',
      onDelete: () => service.removeDepartment(id),
    );
  }

  Future<void> _assign(String id, {bool asHead = false}) async {
    if (busy) return;
    final session = context.read<HomeDataProvider>();
    final candidates = <String, String>{};
    var loaded = false;
    await _run('Loading available employees…', () async {
      final pending = await service.pendingUsers().first;
      for (final doc in pending.docs) {
        candidates[doc.id] = '${doc.data()['name']} · ${doc.data()['email']}';
      }
      if (asHead) {
        final employees = await service.members
            .where('departmentId', isEqualTo: id)
            .get();
        for (final employee in employees.docs) {
          final user = session.userById(employee.id);
          if (user != null)
            candidates[user.id] = '${user.name} · ${user.email}';
        }
      }
      candidates.remove(session.access?.ownerUid);
      loaded = true;
    });
    if (!mounted || !loaded) return;
    final uid = await showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text(asHead ? 'Choose department head' : 'Add employee'),
        children: [
          if (candidates.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('There are no unassigned employees available.'),
            ),
          if (candidates.isEmpty)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Close'),
            ),
          for (final candidate in candidates.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, candidate.key),
              child: Text(candidate.value),
            ),
        ],
      ),
    );
    if (uid != null && mounted) {
      await _run(
        asHead ? 'Assigning department head…' : 'Assigning employee…',
        () => service.assignEmployee(id, uid, asHead: asHead),
      );
    }
  }

  Widget _headDepartment(HomeDataProvider session) {
    final id = session.departmentId;
    if (id == null) return const Center(child: Text('No department assigned.'));
    final name = session.user == null
        ? null
        : session.departmentNameFor(session.user!);
    final people =
        session.users.where((user) => user.departmentId == id).toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    final theme = Theme.of(context);
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.groups_outlined,
                        color: theme.colorScheme.primary,
                        size: 30,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        name ?? 'My department',
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      FilledButton.tonalIcon(
                        onPressed: busy ? null : () => _assign(id),
                        icon: const Icon(Icons.person_add_outlined),
                        label: const Text('Add employee'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text('Department team', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              if (session.usersError != null)
                TextButton(
                  onPressed: session.retry,
                  child: const Text('Retry loading team'),
                )
              else if (session.usersLoading)
                const LoadingStatus('Loading team members…')
              else if (people.isEmpty)
                const Text('No team members yet.')
              else
                for (final user in people)
                  Card(
                    child: ListTile(
                      leading: UserAvatar.forUser(user, radius: 16),
                      title: Text(
                        user.id == session.userId
                            ? '${user.name} (You)'
                            : user.name,
                      ),
                      subtitle: Text(user.email),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ownerDepartments(HomeDataProvider session) {
    if (session.departmentsError != null) {
      return Center(
        child: TextButton(
          onPressed: session.retryDepartments,
          child: const Text('Retry loading departments'),
        ),
      );
    }
    if (session.departmentsLoading) {
      return const LoadingStatus('Loading departments…');
    }
    final departments = session.departmentLabels.entries.toList()
      ..sort((a, b) => a.value.name.compareTo(b.value.name));
    if (departments.isEmpty) {
      return DepartmentSetupPrompt(
        title: 'No departments yet',
        description:
            'Create a department to organize its projects and team members.',
        onCreate: _createDepartment,
      );
    }
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              if (session.usersError != null)
                TextButton(
                  onPressed: session.retry,
                  child: const Text('Retry loading team'),
                ),
              for (final department in departments)
                _departmentCard(session, department.key, department.value),
            ],
          ),
        ),
      ),
    );
  }

  Widget _departmentCard(
    HomeDataProvider session,
    String id,
    DepartmentLabel department,
  ) {
    final theme = Theme.of(context);
    final head = session.userById(department.headUid);
    final memberNames =
        session.users
            .where(
              (user) =>
                  user.departmentId == id &&
                  user.id != department.headUid &&
                  user.id != session.access?.ownerUid,
            )
            .map((user) => user.name)
            .toList()
          ..sort();
    final teamAvailable = !session.usersLoading && session.usersError == null;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 6, 8, 6),
            leading: CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              foregroundColor: theme.colorScheme.onPrimaryContainer,
              child: const Icon(Icons.groups_outlined),
            ),
            title: Text(department.name, style: theme.textTheme.titleMedium),
            trailing: PopupMenuButton<String>(
              enabled: !busy,
              tooltip: 'Department settings',
              onSelected: (action) {
                switch (action) {
                  case 'employee':
                    _assign(id);
                  case 'head':
                    _assign(id, asHead: true);
                  case 'edit':
                    _renameDepartment(id, department.name);
                  case 'clear':
                    _run('Removing head role…', () => service.clearHead(id));
                  case 'delete':
                    _delete(id, department.name);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'employee',
                  child: Text('Add employee'),
                ),
                PopupMenuItem(
                  value: 'head',
                  child: Text(
                    department.headUid == null ? 'Choose head' : 'Change head',
                  ),
                ),
                const PopupMenuItem(
                  value: 'edit',
                  child: Text('Rename department'),
                ),
                if (department.headUid != null)
                  const PopupMenuItem(
                    value: 'clear',
                    child: Text('Remove head role'),
                  ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Delete department'),
                ),
              ],
            ),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListTile(
            dense: true,
            leading: head == null
                ? const Icon(Icons.badge_outlined)
                : UserAvatar.forUser(head, radius: 16),
            title: const Text('Department head'),
            subtitle: Text(
              head?.name ??
                  (department.headUid == null
                      ? 'Unassigned'
                      : session.usersLoading
                      ? 'Loading department head…'
                      : 'Name unavailable'),
            ),
          ),
          ListTile(
            dense: true,
            leading: const Icon(Icons.people_outline),
            title: Text(
              teamAvailable ? 'Members (${memberNames.length})' : 'Members',
            ),
            subtitle: Text(
              session.usersLoading
                  ? 'Loading members…'
                  : !teamAvailable
                  ? 'Member list unavailable'
                  : memberNames.isEmpty
                  ? 'No members yet'
                  : memberNames.join(', '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Departments'),
        actions: [
          if (session.isOwner && session.departmentLabels.isNotEmpty)
            IconButton(
              tooltip: 'Create department',
              icon: const Icon(Icons.add),
              onPressed: busy ? null : _createDepartment,
            ),
        ],
      ),
      body: session.accessError != null
          ? const Center(child: Text('Could not load workspace access.'))
          : session.workspace != null && session.access == null
          ? const LoadingStatus('Loading workspace access…')
          : !session.isAdmin
          ? const Center(child: Text('Department management is unavailable.'))
          : Column(
              children: [
                if (_pendingMessage case final message?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: LoadingStatus(message, compact: true),
                  ),
                Expanded(
                  child: session.isOwner
                      ? _ownerDepartments(session)
                      : _headDepartment(session),
                ),
              ],
            ),
    );
  }
}
