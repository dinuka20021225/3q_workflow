import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_note_tab.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_tab.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:provider/provider.dart';
import 'package:material_ui/material_ui.dart';

import '../../widgets/loading_status.dart';

class CreateProjectPage extends StatelessWidget {
  const CreateProjectPage({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<HomeDataProvider>();
    final user = data.user;
    if (user == null) {
      return Scaffold(
        body: Center(
          child: data.profileError == null
              ? const LoadingStatus('Loading your profile…')
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Unable to load your profile: ${data.profileError}'),
                    TextButton(
                      onPressed: data.retry,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
        ),
      );
    }
    final canCreateProject = !data.isUnassigned && data.isAdmin;
    final note = data.isUnassigned
        ? const _WorkspaceMessage(
            message: 'You can create notes once you join a department.',
          )
        : CreateNoteTab(
            key: ValueKey(user.id),
            user: user,
            firestore: data.workspace?.db,
          );
    final page = Scaffold(
      appBar: AppBar(
        title: Text(
          canCreateProject || data.isUnassigned ? 'Workspace' : 'Notes',
          style: AppTextStyle.headline2,
        ),
        bottom: canCreateProject
            ? const TabBar(
                tabs: [
                  Tab(text: 'Project'),
                  Tab(text: 'Note'),
                ],
              )
            : null,
      ),
      body: canCreateProject
          ? TabBarView(children: [const CreateProjectTab(), note])
          : note,
    );
    return canCreateProject
        ? DefaultTabController(length: 2, child: page)
        : page;
  }
}

class _WorkspaceMessage extends StatelessWidget {
  const _WorkspaceMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(message, textAlign: TextAlign.center),
    ),
  );
}
