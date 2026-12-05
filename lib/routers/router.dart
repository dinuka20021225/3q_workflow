import 'package:firebase_auth/firebase_auth.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/pages/auth_pages/forgot_password_page.dart';
import 'package:_3q_workflow/pages/auth_pages/signin_page.dart';
import 'package:_3q_workflow/pages/auth_pages/signup_page.dart';
import 'package:_3q_workflow/pages/main_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/add_task_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/edit_task_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/ongoing_project_nested_pages/project_detail_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/signout_page.dart';
import 'package:_3q_workflow/pages/wrapper.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';

class RouterClass {
  final GlobalKey<NavigatorState> _rootNavigatorKey =
      GlobalKey<NavigatorState>();

  late final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: "/",
    redirect: (context, state) {
      const publicPaths = {'/', '/signin', '/signup', '/forgotPassword'};
      if (!publicPaths.contains(state.uri.path) &&
          FirebaseAuth.instance.currentUser == null) {
        return '/signin';
      }
      return null;
    },
    errorPageBuilder: (context, state) {
      return MaterialPage(
        child: Scaffold(
          body: Center(child: LottieBuilder.asset("lib/assets/error.json")),
        ),
      );
    },
    routes: [
      /// Main page with bottom navigation
      GoRoute(
        path: "/main",
        builder: (context, state) {
          return MainPage();
        },
      ),
      GoRoute(path: "/", builder: (context, state) => const Wrapper()),

      /// Auth pages
      GoRoute(path: "/signin", builder: (context, state) => const SigninPage()),
      GoRoute(path: "/signup", builder: (context, state) => const SignupPage()),
      GoRoute(
        path: "/forgotPassword",
        builder: (context, state) => const ForgotPasswordPage(),
      ),
      GoRoute(
        path: "/signout",
        builder: (context, state) => const SignoutPage(),
      ),

      /// Nested project & task pages
      GoRoute(
        path: "/projectDetail",
        builder: (context, state) {
          final extra = state.extra;
          if (extra is! Map<String, dynamic> ||
              extra['project'] is! ProjectModel ||
              (extra['project'] as ProjectModel).id?.isNotEmpty != true) {
            return const Scaffold(
              body: Center(
                child: Text(
                  'Project not found. Please reopen it from the project list.',
                ),
              ),
            );
          }
          return ProjectDetailPage(
            projectModel: extra['project'] as ProjectModel,
            taskModel: extra['task'] is TaskModel
                ? extra['task'] as TaskModel
                : null,
          );
        },
      ),
      GoRoute(
        path: "/addTask",
        builder: (context, state) {
          final task = state.extra is TaskModel
              ? state.extra as TaskModel
              : null;
          return AddTaskPage(task: task, projectId: '');
        },
      ),
      GoRoute(
        path: "/editTask",
        builder: (context, state) {
          final task = state.extra is TaskModel
              ? state.extra as TaskModel
              : null;
          return EditTaskPage(task: task, projectId: '');
        },
      ),
      GoRoute(
        path: "/ongoing",
        builder: (context, state) => const MainPage(initialIndex: 1),
      ),
    ],
  );
}
