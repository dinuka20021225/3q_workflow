import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/pages/main_page.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/services/user_service.dart';
import 'package:_3q_workflow/widgets/custom_text_button.dart';
import 'package:_3q_workflow/widgets/home_page_drawer.dart';
import 'package:_3q_workflow/widgets/progress_card.dart';
import 'package:_3q_workflow/widgets/project_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<Map<String, dynamic>> _loadDataFuture;

  @override
  void initState() {
    super.initState();
    _loadDataFuture = _loadData(); // preload once
  }

  Future<Map<String, dynamic>> _loadData() async {
    final user = await AuthService().getCurrentUserModel();
    if (user == null) throw StateError('Please sign in again.');
    final projects = (await ProjectService().getAllProjects())
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final tasks = await TaskService().getAllTasks();
    final users = await UserService().getAllUsers();

    final completedTasks = tasks.where((t) => t.status == 'Completed').length;

    // Gather only ongoing projects
    List<Map<String, dynamic>> ongoingProjectsWithTasks = [];
    for (final project in projects) {
      final taskList = await TaskService()
          .getTasksForProject(project.id!)
          .first;
      if (taskList.isEmpty) {
        ongoingProjectsWithTasks.add({'project': project, 'tasks': taskList});
        continue;
      }

      final completedCount = taskList
          .where((task) => task.status == "Completed")
          .length;
      final completion = completedCount / taskList.length;

      if (completion < 1.0) {
        ongoingProjectsWithTasks.add({'project': project, 'tasks': taskList});
      }
    }

    return {
      'user': user,
      'projectCount': projects.length,
      'completedTasks': completedTasks,
      'userCount': users.length,
      'ongoingProjects': ongoingProjectsWithTasks,
    };
  }

  // Reusable sign out
  Future<void> _signOut(BuildContext context) async {
    try {
      await AuthService().signOut();
      if (mounted) {
        GoRouter.of(context).go("/signin");
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Signed out successfully")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to sign out: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: AppColors.whiteColor,
        surfaceTintColor: AppColors.whiteColor,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: () => setState(() => _loadDataFuture = _loadData()),
          ),
        ],
        title: FutureBuilder(
          future: _loadDataFuture,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return _buildLoadingHeader();
            }
            final user = snapshot.data!['user'] as UserModel;
            return _buildHeader(user);
          },
        ),
      ),
      drawer: FutureBuilder(
        future: _loadDataFuture,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const SizedBox.shrink();
          }
          final user = snapshot.data!['user'] as UserModel;
          return CustomDrawer(user: user, onSignOut: () => _signOut(context));
        },
      ),
      body: FutureBuilder(
        future: _loadDataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Unable to load your dashboard: ${snapshot.error}",
                    style: AppTextStyle.bodyText1,
                  ),
                  TextButton(
                    onPressed: () =>
                        setState(() => _loadDataFuture = _loadData()),
                    child: const Text('Retry'),
                  ),
                  TextButton(
                    onPressed: () => _signOut(context),
                    child: const Text('Sign Out'),
                  ),
                ],
              ),
            );
          }

          final data = snapshot.data!;
          return _buildBody(data);
        },
      ),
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
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Loading...", style: AppTextStyle.headline2),
            Text(
              "Please wait...",
              style: AppTextStyle.bodyText2.copyWith(
                color: AppColors.greyColor,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Header with user info
  Widget _buildHeader(UserModel user) {
    return Row(
      children: [
        CircleAvatar(
          backgroundColor: AppColors.primaryColor.withValues(alpha: 0.2),
          backgroundImage: user.profilePictureUrl.isNotEmpty
              ? NetworkImage(user.profilePictureUrl)
              : null,
          child: user.profilePictureUrl.isEmpty
              ? const Icon(Icons.person, color: Colors.black54)
              : null,
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Hi, ${user.name} 👋", style: AppTextStyle.headline2),
            Text(
              "Welcome back to 3Q Workflow",
              style: AppTextStyle.bodyText2.copyWith(
                color: AppColors.greyColor,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Main body content
  Widget _buildBody(Map<String, dynamic> data) {
    final projectCount = data['projectCount'] as int;
    final completedTasks = data['completedTasks'] as int;
    final userCount = data['userCount'] as int;
    final ongoingProjects =
        data['ongoingProjects'] as List<Map<String, dynamic>>;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Quick Stats
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ProgressCard(
                label: "Projects",
                value: projectCount,
                icon: FontAwesomeIcons.folder,
              ),
              ProgressCard(
                label: "Completed",
                value: completedTasks,
                icon: FontAwesomeIcons.circleCheck,
              ),
              ProgressCard(
                label: "Users",
                value: userCount,
                icon: FontAwesomeIcons.users,
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Recent Projects Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Recent Projects", style: AppTextStyle.headline2),
              CustomTextButton(
                text: "See All",
                onPressed: () {
                  // Access the MainPage state to change tab
                  final mainPageState = context
                      .findAncestorStateOfType<MainPageState>();
                  if (mainPageState != null && mainPageState.mounted) {
                    mainPageState.changeTab(
                      1,
                    ); // Switch to Ongoing tab (index 1)
                  }
                },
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
              itemCount: ongoingProjects.length > 3
                  ? 3
                  : ongoingProjects.length, // show max 3
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final projectData = ongoingProjects[index];
                final project = projectData['project'] as ProjectModel;
                final tasks = projectData['tasks'] as List<TaskModel>;

                return ProjectCard(
                  project: project,
                  tasks: tasks,
                  isAdmin: false,
                  createdAt: project.createdAt,
                  showCompletedDate: false,
                  onTap: () {
                    GoRouter.of(context).push(
                      "/projectDetail",
                      extra: {'project': project, 'task': null},
                    );
                  },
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
          Text("No ongoing projects 🎉", style: AppTextStyle.headline3),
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
