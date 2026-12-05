import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/task_model.dart';
import '../provider/home_data_provider.dart';
import 'user_avatar.dart';

class ProjectTeam extends StatelessWidget {
  const ProjectTeam({super.key, required this.tasks, this.compact = false});

  final List<TaskModel> tasks;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final data = context.watch<HomeDataProvider?>();
    final theme = Theme.of(context);
    final assigned = <String, ({String? name, int count})>{};
    for (final task in tasks) {
      final id = task.assignedUserId;
      if (id == null || id.isEmpty) continue;
      final name = task.assignedUserName?.trim();
      final previous = assigned[id];
      assigned[id] = (
        name: previous?.name ?? (name == null || name.isEmpty ? null : name),
        count: (previous?.count ?? 0) + 1,
      );
    }
    if (assigned.isEmpty) {
      return compact
          ? const SizedBox.shrink()
          : const Text('No one assigned yet');
    }

    final people =
        [
          for (final entry in assigned.entries)
            (
              id: entry.key,
              profile: data?.userById(entry.key),
              name:
                  data?.userById(entry.key)?.name ??
                  entry.value.name ??
                  'Unnamed assignee',
              count: entry.value.count,
            ),
        ]..sort((a, b) {
          final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          return byName == 0 ? a.id.compareTo(b.id) : byName;
        });

    if (compact) {
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('Team', style: theme.textTheme.bodySmall),
          for (final person in people.take(3))
            Semantics(
              label: person.name,
              child: UserAvatar(
                name: person.name,
                userId: person.id,
                firstName: person.profile?.firstName,
                lastName: person.profile?.lastName,
                radius: 12,
              ),
            ),
          if (people.length > 3)
            Text('+${people.length - 3}', style: theme.textTheme.labelMedium),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final person in people)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: UserAvatar(
              name: person.name,
              userId: person.id,
              firstName: person.profile?.firstName,
              lastName: person.profile?.lastName,
              radius: 16,
            ),
            title: Text(person.name),
            subtitle: Text(
              '${person.count} ${person.count == 1 ? 'task' : 'tasks'}',
            ),
          ),
      ],
    );
  }
}
