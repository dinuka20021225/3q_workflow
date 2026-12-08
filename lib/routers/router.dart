import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../models/project_model.dart';
import '../models/project_stage.dart';
import '../pages/auth_pages/forgot_password_page.dart';
import '../pages/auth_pages/signin_page.dart';
import '../pages/auth_pages/signup_page.dart';
import '../pages/main_page.dart';
import '../pages/navigation_pages/create_department_page.dart';
import '../pages/navigation_pages/create_project_page.dart';
import '../pages/navigation_pages/departments_page.dart';
import '../pages/navigation_pages/daily_work_page.dart';
import '../pages/navigation_pages/home_page.dart';
import '../pages/navigation_pages/ongoing_project_nested_pages/project_detail_page.dart';
import '../pages/navigation_pages/ongoing_project_page.dart';
import '../pages/navigation_pages/signout_page.dart';
import '../pages/navigation_pages/reviews_page.dart';
import '../pages/navigation_pages/users_page.dart';
import '../provider/home_data_provider.dart';
import 'route_paths.dart';
import '../widgets/loading_status.dart';

GoRouter createAppRouter(
  HomeDataProvider session, {
  String initialLocation = '/',
}) {
  const publicPaths = {'/', '/signin', '/signup', '/forgotPassword'};
  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: session.sessionChanges,
    redirect: (context, state) {
      final path = state.uri.path;
      final isPublic = publicPaths.contains(path);
      final destination = authDestination(state.uri);
      if (!session.authReady) {
        if (path == '/loading' || isPublic) return null;
        return authLocation('/loading', state.uri.toString());
      }
      if (session.userId == null) {
        if (path == '/' || path == '/loading') {
          return authLocation('/signin', destination);
        }
        if (!isPublic) return authLocation('/signin', state.uri.toString());
        return null;
      }
      // Firebase signs the user in before registration finishes writing the profile.
      if (path == '/signup' && session.user == null) return null;
      if (isPublic || path == '/loading') return destination ?? '/main';
      return null;
    },
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Page not found')),
      body: Center(
        child: TextButton(
          onPressed: () => context.go('/'),
          child: const Text('Go to Home'),
        ),
      ),
    ),
    routes: [
      GoRoute(path: '/', builder: (_, _) => const _LoadingPage()),
      GoRoute(path: '/loading', builder: (_, _) => const _LoadingPage()),
      GoRoute(path: '/signin', builder: (_, _) => const SigninPage()),
      GoRoute(path: '/signup', builder: (_, _) => const SignupPage()),
      GoRoute(
        path: '/forgotPassword',
        builder: (_, _) => const ForgotPasswordPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainPage(navigationShell: shell),
        branches: [
          _branch('/main', const HomePage()),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/projects',
                builder: (_, _) => const OngoingProjectPage(),
              ),
              GoRoute(
                path: '/urgent-projects',
                builder: (_, _) => const OngoingProjectPage(urgentOnly: true),
              ),
              GoRoute(
                path: '/ongoing',
                builder: (_, _) =>
                    const OngoingProjectPage(stage: ProjectStage.ongoing),
              ),
              GoRoute(
                path: '/not-started',
                builder: (_, _) =>
                    const OngoingProjectPage(stage: ProjectStage.notStarted),
              ),
            ],
          ),
          _branch('/create', const CreateProjectPage()),
          _branch(
            '/finished',
            const OngoingProjectPage(stage: ProjectStage.finished),
          ),
          _branch('/users', const UsersPage()),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/today',
                builder: (_, state) => DailyWorkPage(
                  team: state.uri.queryParameters['view'] == 'team',
                  myWork: state.uri.queryParameters['view'] == 'my-work',
                  departmentId: state.uri.queryParameters['department'],
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/team-today',
        builder: (_, _) => const DailyWorkPage(team: true),
      ),
      GoRoute(path: '/departments', builder: (_, _) => const DepartmentsPage()),
      GoRoute(
        path: '/departments/new',
        builder: (_, _) => const CreateDepartmentPage(),
      ),
      GoRoute(path: '/profile', builder: (_, _) => const SignoutPage()),
      GoRoute(path: '/reviews', builder: (_, _) => const ReviewsPage()),
      GoRoute(path: '/signout', redirect: (_, _) => '/profile'),
      GoRoute(
        path: '/projects/:projectId',
        builder: (_, state) => ProjectDetailPage(
          projectId: state.pathParameters['projectId']!,
          focusTaskId: state.uri.queryParameters['task'],
        ),
      ),
      GoRoute(
        path: '/projectDetail',
        redirect: (_, state) {
          final extra = state.extra;
          final project = extra is Map ? extra['project'] : null;
          final id = project is ProjectModel ? project.id : null;
          return id == null || id.isEmpty ? '/projects' : projectLocation(id);
        },
      ),
    ],
  );
}

StatefulShellBranch _branch(String path, Widget page) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (_, _) => page)],
);

class _LoadingPage extends StatelessWidget {
  const _LoadingPage();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: LoadingStatus('Opening workspace…'));
}
