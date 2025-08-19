import 'package:_3q_workflow/pages/navigation_pages/create_project_page.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';
import '../models/project_model.dart';
import '../models/task_model.dart';
import '../pages/auth_pages/forgot_password_page.dart';
import '../pages/auth_pages/signin_page.dart';
import '../pages/auth_pages/signup_page.dart';
import '../pages/main_home.dart';
import '../pages/main_page.dart';
import '../pages/navigation_pages/create_project_nested_pages/add_task_page.dart';
import '../pages/navigation_pages/create_project_nested_pages/edit_task_page.dart';
import '../pages/navigation_pages/ongoing_project_nested_pages/project_detail_page.dart';
import '../pages/navigation_pages/ongoing_project_page.dart';
import '../pages/navigation_pages/signout_page.dart';

class RouterClass {
  final GlobalKey<NavigatorState> _rootNavigatorKey =
      GlobalKey<NavigatorState>();

  GoRouter get router => GoRouter(
        navigatorKey: _rootNavigatorKey,
        initialLocation: "/",
        errorPageBuilder: (context, state) {
          return MaterialPage(
            child: Scaffold(
              body: Center(
                child: LottieBuilder.asset("lib/assets/error.json"),
              ),
            ),
          );
        },
        routes: [
          GoRoute(
            path: "/",
            builder: (context, state) => MainHome(),
          ),
          GoRoute(
            path: "/signup",
            builder: (context, state) => SignupPage(),
          ),
          GoRoute(
            path: "/mainPage",
            builder: (context, state) {
              final tabIndex = state.uri.queryParameters['tab'] ?? '0';
              return MainPage(initialTabIndex: int.tryParse(tabIndex) ?? 0);
            },
          ),
          GoRoute(
            path: "/signin",
            builder: (context, state) => SigninPage(),
          ),
          GoRoute(
            path: "/forgotPassword",
            builder: (context, state) => ForgotPasswordPage(),
          ),
          GoRoute(
            path: "/signout",
            builder: (context, state) => SignoutPage(),
          ),
          GoRoute(
            path: "/addTask",
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) {
              final task = state.extra as TaskModel?;
              return AddTaskPage(task: task, projectId: '');
            },
          ),
          GoRoute(
            path: "/editTask",
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) {
              final task = state.extra as TaskModel?;
              return EditTaskPage(task: task, projectId: '');
            },
          ),
          GoRoute(
            path: "/ongoingProjects",
            builder: (context, state) => const OngoingProjectPage(),
          ),
          GoRoute(
            path: "/projectDetail",
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) {
              final extra = state.extra as Map<String, dynamic>;
              return ProjectDetailPage(
                projectModel: extra['project'] as ProjectModel,
                taskModel: extra['task'] as TaskModel?,
              );
            },
          ),
          GoRoute(
            path: "/createProject",
            pageBuilder: (context, state) => MaterialPage(
              key: state.pageKey,
              child: const CreateProjectPage(),
            ),
          ),
        ],
      );
}
