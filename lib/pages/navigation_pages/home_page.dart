import 'package:_3q_workflow/widgets/appearance_button.dart';

import '../../widgets/focus_panel.dart';

import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:_3q_workflow/routers/route_paths.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/widgets/custom_text_button.dart';
import 'package:_3q_workflow/widgets/home_page_drawer.dart';
import 'package:_3q_workflow/widgets/project_card.dart';
import 'package:_3q_workflow/widgets/user_avatar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Future<void> _signOut(BuildContext context) async {
    try {
      await AuthService().signOut();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to sign out: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<HomeDataProvider>();
    final user = data.user;
    final error = data.accessError ?? data.profileError ?? data.projectsError;
    return Scaffold(
      appBar: AppBar(
        actions: const [AppearanceButton()],
        toolbarHeight:
            56 +
            (MediaQuery.textScalerOf(context).scale(40) - 40).clamp(0, 140),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: user == null ? _buildLoadingHeader() : _buildHeader(user),
      ),
      drawer: user == null
          ? null
          : CustomDrawer(
              user: user,
              onSignOut: () => _signOut(context),
              onProfileTap: () => context.push('/profile'),
              additionalTiles: [
                if (data.workspace != null && data.isAdmin)
                  Builder(
                    builder: (drawerContext) => ListTile(
                      leading: const Icon(Icons.groups),
                      title: const Text('Departments'),
                      onTap: () {
                        Scaffold.of(drawerContext).closeDrawer();
                        context.push('/departments');
                      },
                    ),
                  ),
              ],
            ),
      body: error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Unable to load your dashboard: $error'),
                  if (data.accessError == null)
                    TextButton(
                      onPressed: data.retry,
                      child: const Text('Retry'),
                    ),
                  TextButton(
                    onPressed: () => _signOut(context),
                    child: const Text('Sign Out'),
                  ),
                ],
              ),
            )
          : user == null || data.projectsLoading
          ? const Center(child: CircularProgressIndicator())
          : data.isUnassigned
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Your dashboard will show projects and tasks once you join a department.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _buildBody(context, data),
    );
  }

  // Header while loading
  Widget _buildLoadingHeader() {
    return Row(
      children: [
        CircleAvatar(
          backgroundColor: AppColors.primaryColor.withValues(alpha: 0.5),
          child: const Icon(Icons.person, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Loading...",
                style: AppTextStyle.headline2,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                "Please wait...",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.bodyText2.copyWith(
                  color: AppColors.greyColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Header with user info
  Widget _buildHeader(UserModel user) {
    return Row(
      children: [
        UserAvatar.forUser(
          user,
          backgroundColor: AppColors.primaryColor.withValues(alpha: 0.2),
          foregroundColor: Colors.black54,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Hi, ${user.name}",
                style: AppTextStyle.headline2,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                "3Q Workflow",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.bodyText2.copyWith(
                  color: AppColors.greyColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Main body content
  Widget _buildBody(BuildContext context, HomeDataProvider data) {
    final ongoingProjects = data.projects
        .where((project) => !data.isCompleted(project))
        .take(3)
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            MaterialLocalizations.of(context).formatFullDate(DateTime.now()),
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          Text(
            'Workspace',
            style: Theme.of(context).textTheme.displaySmall
                ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1.4),
          ),
          const SizedBox(height: 16),
          if (data.workspace != null) ...[
            FocusPanel(
              icon: Icons.checklist_rounded,
              title: data.isOwner ? 'Team progress' : 'Today’s Work',
              description: data.isOwner
                  ? 'See employee progress and submitted time charts.'
                  : 'Plan your day and tick off what you finish.',
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.mint,
                      foregroundColor: AppColors.indigo,
                    ),
                    onPressed: () => context.go('/today'),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text(
                      data.isOwner ? 'View progress' : 'My checklist',
                    ),
                  ),
                  if (!data.isOwner && data.departmentId != null)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Color(0x80FFFFFF)),
                      ),
                      onPressed: () => context.push('/team-today'),
                      child: const Text('Department charts'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
          // Recent Projects Section
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text("Recent Projects", style: AppTextStyle.headline2),
              ),
              const SizedBox(width: 8),
              CustomTextButton(
                text: "See All",
                onPressed: () => context.go('/ongoing'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (ongoingProjects.isEmpty)
            _buildEmptyProjects()
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: ongoingProjects.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final project = ongoingProjects[index];
                final tasks = data.tasksFor(project.id);

                return ProjectCard(
                  project: project,
                  tasks: tasks,
                  isAdmin: false,
                  createdAt: project.createdAt,
                  showCompletedDate: false,
                  onTap: () => context.push(projectLocation(project.id!)),
                );
              },
            ),
        ],
      ),
    );
  }

  // Empty state for projects
  Widget _buildEmptyProjects() {
    return Center(
      child: Column(
        children: [
          FaIcon(
            FontAwesomeIcons.clipboardList,
            size: 60,
            color: AppColors.greyColor.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 10),
          Text("No ongoing projects", style: AppTextStyle.headline3),
          const SizedBox(height: 5),
          Text(
            "You're all caught up for now.",
            style: AppTextStyle.bodyText2.copyWith(color: AppColors.greyColor),
          ),
        ],
      ),
    );
  }
}
