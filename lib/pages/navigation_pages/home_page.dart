import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/personal_project_work.dart';
import '../../models/user_model.dart';
import '../../provider/home_data_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/home_my_work.dart';
import '../../widgets/home_page_drawer.dart';
import '../../widgets/home_recent_projects.dart';
import '../../widgets/home_team_overview.dart';
import '../../widgets/project_deadline_clock.dart';
import '../../widgets/user_avatar.dart';
import '../../widgets/loading_status.dart';

import 'reviews_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _signingOut = false;

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await AuthService().signOut();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not sign out. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<HomeDataProvider>();
    final user = data.user;
    final error = data.accessError ?? data.profileError ?? data.projectsError;
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.brightness == Brightness.light
          ? const Color(0xFFF6F8F7)
          : theme.scaffoldBackgroundColor,
      drawer: user == null
          ? null
          : CustomDrawer(
              user: user,
              onSignOut: _signOut,
              onProfileTap: () => context.push('/profile'),
              additionalTiles: [
                if (data.workspace != null && data.isAdmin)
                  Builder(
                    builder: (drawerContext) => ListTile(
                      leading: const Icon(Icons.groups_outlined),
                      title: const Text('Departments'),
                      onTap: () {
                        Scaffold.of(drawerContext).closeDrawer();
                        context.push('/departments');
                      },
                    ),
                  ),
              ],
            ),
      body: _signingOut
          ? const LoadingStatus('Signing out…')
          : SafeArea(
              bottom: false,
              child: Column(
                children: [
                  if (user != null) _WorkspaceHeader(user: user),
                  Expanded(
                    child: error != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('Could not load your workspace.'),
                                if (data.accessError == null)
                                  TextButton(
                                    onPressed: data.retry,
                                    child: const Text('Retry'),
                                  )
                                else
                                  TextButton(
                                    onPressed: _signOut,
                                    child: const Text('Sign out'),
                                  ),
                              ],
                            ),
                          )
                        : user == null || data.projectsLoading
                        ? const LoadingStatus('Loading workspace…')
                        : ProjectDeadlineClock(
                            builder: (context, now) =>
                                _workspace(context, data, now),
                          ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _workspace(BuildContext context, HomeDataProvider data, DateTime now) {
    final work = personalProjectWork(
      projects: data.projects,
      tasksFor: data.tasksFor,
      userId: data.user!.id,
      now: now,
    );
    final manager = data.isOwner || data.access?.head == true;
    final showPersonal =
        work.projects.isNotEmpty || (!manager && work.running == null);
    final runningEntry = data.timeEntries
        .where((entry) => entry.id == work.running?.task.activeSessionId)
        .firstOrNull;
    final title = Theme.of(context).textTheme.headlineLarge
        ?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -1.15);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 9, 16, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Workspace', style: title),
              const SizedBox(height: 16),
              if (data.isUnassigned)
                const ListTile(
                  leading: Icon(Icons.groups_outlined),
                  title: Text('Department assignment pending'),
                  subtitle: Text(
                    'Your dashboard will show projects and tasks once you join a department.',
                  ),
                )
              else ...[
                if (work.running case final running?) ...[
                  HomeRunningTask(work: running, entry: runningEntry),
                  const SizedBox(height: 16),
                ],
                if (data.workspace != null) ReviewQueueLink(session: data),
                if (showPersonal) ...[
                  HomeMyWork(
                    projects: work.projects.take(3).toList(),
                    counts: work.counts,
                    now: now,
                  ),
                  if (manager) const SizedBox(height: 20),
                ],
                if (manager)
                  HomeTeamOverview(
                    data: data,
                    now: now,
                    highlight: work.running == null,
                  ),
                HomeRecentProjects(
                  data: data,
                  highlightedProjectIds: {
                    if (work.running case final running?) running.project.id!,
                    for (final item in work.projects.take(3)) item.project.id!,
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkspaceHeader extends StatelessWidget {
  const _WorkspaceHeader({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 746),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 8, 16, 8),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Open menu',
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu_rounded),
              ),
              const SizedBox(width: 5),
              UserAvatar.forUser(user, radius: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Hi, ${user.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.32,
                      ),
                    ),
                    Text(
                      '3Q Workflow',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Account settings',
                onPressed: () => context.push('/profile'),
                style: IconButton.styleFrom(
                  backgroundColor: colors.surfaceContainerHigh,
                  foregroundColor: colors.onSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.settings_outlined, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
