import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../provider/home_data_provider.dart';
import '../../widgets/user_avatar.dart';

class DepartmentsPage extends StatefulWidget {
  const DepartmentsPage({super.key});
  @override
  State<DepartmentsPage> createState() => _DepartmentsPageState();
}

class _DepartmentsPageState extends State<DepartmentsPage> {
  late final service = context.read<HomeDataProvider>().workspace!;
  late final departments = service.departments.orderBy('name').snapshots();
  bool busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _nameDepartment({String? id, String name = ''}) =>
      _run(() async {
        var value = name;
        final result = await showDialog<String>(
          context: context,
          builder: (dialog) => AlertDialog(
            scrollable: true,
            title: Text(id == null ? 'Create department' : 'Edit department'),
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
                  if (value.trim().isNotEmpty)
                    Navigator.pop(dialog, value.trim());
                },
                child: const Text('Save'),
              ),
            ],
          ),
        );
        if (result == null || !mounted) return;
        if (id == null) {
          await service.createDepartment(result);
        } else {
          await service.renameDepartment(id, result);
        }
      });

  Future<void> _delete(String id, String name) => _run(() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text('Delete $name?'),
        content: const Text('Only empty departments can be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await service.removeDepartment(id);
  });

  Future<void> _assign(String id, {bool asHead = false}) => _run(() async {
    final session = context.read<HomeDataProvider>();
    final pending = await service.pendingUsers().first;
    final candidates = <String, String>{
      for (final doc in pending.docs)
        doc.id: '${doc.data()['name']} · ${doc.data()['email']}',
    };
    if (asHead) {
      final employees = await service.members
          .where('departmentId', isEqualTo: id)
          .get();
      for (final employee in employees.docs) {
        final user = session.userById(employee.id);
        if (user != null) candidates[user.id] = '${user.name} · ${user.email}';
      }
    }
    candidates.remove(session.access?.ownerUid);
    if (!mounted) return;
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
    if (uid != null && mounted)
      await service.assignEmployee(id, uid, asHead: asHead);
  });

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
                      if (busy) const LinearProgressIndicator(),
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
                const Center(child: CircularProgressIndicator())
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

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Departments'),
        actions: [
          if (session.isOwner)
            IconButton(
              tooltip: 'Create department',
              icon: const Icon(Icons.add),
              onPressed: busy ? null : () => _nameDepartment(),
            ),
        ],
      ),
      body: !session.isAdmin
          ? const Center(child: Text('Department management is unavailable.'))
          : !session.isOwner
          ? _headDepartment(session)
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: departments,
              builder: (context, snapshot) {
                if (snapshot.hasError)
                  return Center(
                    child: Text(
                      'Unable to load departments: ${snapshot.error}',
                    ),
                  );
                if (!snapshot.hasData)
                  return const Center(child: CircularProgressIndicator());
                return ListView(
                  children: [
                    for (final entry in snapshot.data!.docs.where(
                      (doc) => doc.data()['archived'] != true,
                    ))
                      Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.data()['name'] as String,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                session
                                        .userById(
                                          entry.data()['headUid'] as String?,
                                        )
                                        ?.name ??
                                    'No department head',
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  FilledButton.tonalIcon(
                                    onPressed: busy
                                        ? null
                                        : () => _assign(entry.id),
                                    icon: const Icon(Icons.person_add_outlined),
                                    label: const Text('Add employee'),
                                  ),
                                  TextButton(
                                    onPressed: busy
                                        ? null
                                        : () => _assign(entry.id, asHead: true),
                                    child: const Text('Choose head'),
                                  ),
                                  PopupMenuButton<String>(
                                    enabled: !busy,
                                    tooltip: 'Department settings',
                                    onSelected: (action) {
                                      final name =
                                          entry.data()['name'] as String;
                                      switch (action) {
                                        case 'edit':
                                          _nameDepartment(
                                            id: entry.id,
                                            name: name,
                                          );
                                        case 'clear':
                                          _run(
                                            () => service.clearHead(entry.id),
                                          );
                                        case 'delete':
                                          _delete(entry.id, name);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      const PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Rename department'),
                                      ),
                                      if (entry.data()['headUid'] != null)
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
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}
