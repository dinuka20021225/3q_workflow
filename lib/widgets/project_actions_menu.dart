import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/project_model.dart';
import '../pages/navigation_pages/create_project_nested_pages/edit_project_page.dart';
import '../provider/home_data_provider.dart';
import '../services/project_service.dart';
import 'pending_confirmation.dart';

Future<bool> confirmProjectDeletion(
  BuildContext context,
  ProjectModel project,
) async {
  final id = project.id;
  final session = context.read<HomeDataProvider>();
  if (id == null || !session.canDeleteProject(project)) return false;
  final messenger = ScaffoldMessenger.of(context);
  final deleted = await confirmDeletion(
    context,
    title: 'Delete ${project.projectName}?',
    description: 'This will permanently delete the project and all its tasks.',
    pendingMessage: 'Deleting project…',
    errorMessage: 'Could not delete the project. Try again.',
    onDelete: () async {
      if (!context.mounted || !session.canDeleteProject(project)) {
        throw StateError('Project deletion is no longer available.');
      }
      await ProjectService(firestore: session.workspace?.db)
          .deleteProjectWithTasks(id);
    },
  );
  if (deleted && messenger.mounted) {
    messenger.showSnackBar(const SnackBar(content: Text('Project deleted')));
  }
  return deleted;
}

enum _ProjectAction { edit, priority, delete }

class ProjectActionsMenu extends StatefulWidget {
  const ProjectActionsMenu({super.key, required this.project, this.onDeleted});

  final ProjectModel project;
  final VoidCallback? onDeleted;

  @override
  State<ProjectActionsMenu> createState() => _ProjectActionsMenuState();
}

class _ProjectActionsMenuState extends State<ProjectActionsMenu> {
  _ProjectAction? _pendingAction;

  Future<void> _run(_ProjectAction action) async {
    final project = widget.project;
    final id = project.id;
    final session = context.read<HomeDataProvider>();
    if (_pendingAction != null ||
        id == null ||
        !session.canEditProject(project))
      return;
    final onDeleted = widget.onDeleted;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _pendingAction = action);
    try {
      switch (action) {
        case _ProjectAction.edit:
          await Navigator.of(context, rootNavigator: true).push<void>(
            MaterialPageRoute(
              builder: (_) => EditProjectPage(project: project),
            ),
          );
        case _ProjectAction.priority:
          final urgent = !project.isUrgent;
          await ProjectService(firestore: session.workspace?.db)
              .updateProject(id, isUrgent: urgent);
          if (messenger.mounted) {
            messenger.showSnackBar(
              SnackBar(
                content: Text(
                  urgent ? 'Project marked urgent' : 'Project marked normal',
                ),
              ),
            );
          }
        case _ProjectAction.delete:
          if (await confirmProjectDeletion(context, project)) onDeleted?.call();
      }
    } catch (_) {
      if (messenger.mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Could not update the project. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pendingAction = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canDelete = context.watch<HomeDataProvider>().canDeleteProject(
      widget.project,
    );
    if (_pendingAction == _ProjectAction.priority) {
      return SizedBox.square(
        dimension: 44,
        child: Center(
          child: Semantics(
            liveRegion: true,
            child: const Tooltip(
              message: 'Updating priority…',
              excludeFromSemantics: true,
              child: SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: 'Updating priority…',
                ),
              ),
            ),
          ),
        ),
      );
    }
    return PopupMenuButton<_ProjectAction>(
      enabled: _pendingAction == null,
      tooltip: 'Project actions',
      onSelected: _run,
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: _ProjectAction.edit,
          child: Text('Edit project'),
        ),
        PopupMenuItem(
          value: _ProjectAction.priority,
          child: Text(
            widget.project.isUrgent ? 'Mark as normal' : 'Mark as urgent',
          ),
        ),
        if (canDelete)
          const PopupMenuItem(
            value: _ProjectAction.delete,
            child: Text('Delete project'),
          ),
      ],
    );
  }
}
