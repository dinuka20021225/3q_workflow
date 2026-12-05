import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:_3q_workflow/services/user_service.dart';
import 'package:_3q_workflow/widgets/user_avatar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class UsersPage extends StatefulWidget {
  const UsersPage({super.key});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  late final _userService = UserService();
  String _query = '';

  Future<void> _deleteUser(UserModel user) async {
    final data = context.read<HomeDataProvider>();
    final currentUserId = data.userId;
    if (!data.isOwner || user.id == currentUserId) return;

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('Confirm Deletion'),
          content: Text(
            'Are you sure you want to delete ${user.name}? This removes their app profile. Their sign-in account will still exist.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );

      if (confirmed != true ||
          !mounted ||
          data.userId != currentUserId ||
          !data.isOwner)
        return;
      await _userService.deleteProfile(
        user.id,
        removeMembership: data.workspace != null,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${user.name} app profile has been removed'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete user: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _manageDepartment(UserModel user) async {
    final session = context.read<HomeDataProvider>();
    if (!session.isOwner) return;
    final workspace = session.workspace!;
    try {
      final snapshot = await workspace.departments.orderBy('name').get();
      if (!mounted || !session.isOwner) return;
      final selected = await showDialog<({String? departmentId})>(
        context: context,
        builder: (dialog) => SimpleDialog(
          title: Text('Change department for ${user.name}'),
          children: [
            if (user.departmentId != null)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog, (departmentId: null)),
                child: const Text('Unassign department'),
              ),
            for (final department in snapshot.docs)
              if (department.data()['archived'] != true &&
                  department.id != user.departmentId)
                SimpleDialogOption(
                  onPressed: () =>
                      Navigator.pop(dialog, (departmentId: department.id)),
                  child: Text(department.data()['name'] as String),
                ),
          ],
        ),
      );
      if (selected == null || !mounted || !session.isOwner) return;
      await workspace.changeEmployeeDepartment(user.id, selected.departmentId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Department access updated.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not change department access: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<HomeDataProvider>();
    final currentUserId = data.userId;
    final filteredUsers =
        data.users
            .where(
              (user) =>
                  user.name.toLowerCase().contains(_query) ||
                  user.email.toLowerCase().contains(_query),
            )
            .toList()
          ..sort((a, b) {
            if (a.id == currentUserId) return -1;
            if (b.id == currentUserId) return 1;
            if (data.workspace != null && !data.isUnassigned) {
              final rank = data
                  .roleFor(a)
                  .index
                  .compareTo(data.roleFor(b).index);
              if (rank != 0) return rank;
            } else if (a.isAdmin != b.isAdmin) {
              return a.isAdmin ? -1 : 1;
            }
            return a.name.compareTo(b.name);
          });
    return Scaffold(
      appBar: AppBar(title: Text("People", style: AppTextStyle.headline2)),
      body: SafeArea(
        child: data.usersLoading
            ? const Center(child: CircularProgressIndicator())
            : data.usersError != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Failed to load users.'),
                    TextButton(
                      onPressed: data.retry,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: data.isUnassigned
                            ? 'Search by name'
                            : 'Search by name or email',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onChanged: (query) =>
                          setState(() => _query = query.trim().toLowerCase()),
                    ),
                  ),
                  Expanded(
                    child: filteredUsers.isEmpty
                        ? const Center(child: Text("No users found."))
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            itemCount: filteredUsers.length,
                            itemBuilder: (context, index) {
                              final user = filteredUsers[index];
                              final isCurrentUser = user.id == currentUserId;
                              final displayName = isCurrentUser
                                  ? "${user.name} (You)"
                                  : user.name;

                              return Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      UserAvatar.forUser(user, radius: 16),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              displayName,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium,
                                            ),
                                            if (!data.isUnassigned)
                                              Text(
                                                user.email,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall,
                                              ),
                                            if (data.isUnassigned
                                                    ? null
                                                    : data.departmentNameFor(
                                                        user,
                                                      )
                                                case final String department
                                                when department.isNotEmpty)
                                              Text(
                                                department,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall,
                                              ),
                                          ],
                                        ),
                                      ),
                                      if (data.isOwner)
                                        PopupMenuButton<String>(
                                          tooltip: 'Actions for ${user.name}',
                                          onSelected: (action) {
                                            if (action == 'department') {
                                              _manageDepartment(user);
                                            } else {
                                              _deleteUser(user);
                                            }
                                          },
                                          itemBuilder: (_) => [
                                            const PopupMenuItem(
                                              value: 'department',
                                              child: Text('Change department'),
                                            ),
                                            if (!isCurrentUser)
                                              const PopupMenuItem(
                                                value: 'remove',
                                                child: Text('Remove profile'),
                                              ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}
