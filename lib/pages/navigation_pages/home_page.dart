import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/services/user_service.dart';
import 'package:_3q_workflow/widgets/confirmationDialog.dart';
import 'package:_3q_workflow/widgets/custom_text_button.dart';
import 'package:_3q_workflow/widgets/project_card.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final Future<Map<String, dynamic>> _loadDataFuture;

  @override
  void initState() {
    super.initState();
    _loadDataFuture = _loadData(); // Load once and cache the Future
  }

  Future<Map<String, dynamic>> _loadData() async {
    final user = await AuthService().getCurrentUserModel();
    final projects = (await ProjectService().getAllProjects())
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final tasks = await TaskService().getAllTasks();
    final users = await UserService().getAllUsers();

    final completedTasks = tasks.where((t) => t.status == 'Completed').length;

    List<Map<String, dynamic>> ongoingProjectsWithTasks = [];
    for (final project in projects) {
      final taskList =
          await TaskService().getTasksForProject(project.id!).first;
      if (taskList.isEmpty) continue;

      final completedCount =
          taskList.where((task) => task.status == "Completed").length;
      final completion = completedCount / taskList.length;

      if (completion < 1.0) {
        ongoingProjectsWithTasks.add({
          'project': project,
          'tasks': taskList,
        });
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: AppColors.whiteColor,
        surfaceTintColor: AppColors.whiteColor,
        title: FutureBuilder(
          future: _loadDataFuture,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.primaryColor.withOpacity(0.5),
                    child: Icon(Icons.person),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Loading...", style: AppTextStyle.headline2),
                      Text("Please wait...",
                          style: AppTextStyle.bodyText2
                              .copyWith(color: AppColors.greyColor)),
                    ],
                  ),
                ],
              );
            }
            final user = snapshot.data!['user'] as UserModel;
            return Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.primaryColor.withOpacity(0.2),
                  child: Image(
                    image: NetworkImage(user.profilePictureUrl),
                    //fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Hi, ${user.name} 👋", style: AppTextStyle.headline2),
                    Text("Welcome back to 3Q Workflow",
                        style: AppTextStyle.bodyText2
                            .copyWith(color: AppColors.greyColor)),
                  ],
                ),
              ],
            );
          },
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: Icon(FontAwesomeIcons.bell, color: AppColors.blackColor),
          ),
        ],
      ),
      drawer: _buildDrawer(context),
      body: FutureBuilder(
        future: _loadDataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }

          final data = snapshot.data!;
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
                    _buildStatCard(
                        "Projects", projectCount, FontAwesomeIcons.folder),
                    _buildStatCard("Completed", completedTasks,
                        FontAwesomeIcons.checkCircle),
                    _buildStatCard("Users", userCount, FontAwesomeIcons.users),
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
                        context.go('/mainPage?tab=1');
                      },
                    )
                  ],
                ),
                const SizedBox(height: 12),

                if (ongoingProjects.isEmpty)
                  Center(
                    child: Text("No ongoing projects 🎉",
                        style: AppTextStyle.bodyText2),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount:
                        ongoingProjects.length > 3 ? 3 : ongoingProjects.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 16),
                    itemBuilder: (context, index) {
                      final projectData = ongoingProjects[index];
                      final project = projectData['project'] as ProjectModel;
                      final tasks = projectData['tasks'] as List<TaskModel>;

                      return ProjectCard(
                        project: project,
                        tasks: tasks,
                        isAdmin: true,
                        createdAt: project.createdAt,
                        showCompletedDate: false,
                        onTap: () {
                          GoRouter.of(context).push("/projectDetail", extra: {
                            'project': project,
                            'task': tasks.isNotEmpty ? tasks.first : null,
                          });
                        },
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primaryColor,
        onPressed: () {},
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  // Drawer widget
  Widget _buildDrawer(BuildContext context) {
    return FutureBuilder(
      future: _loadDataFuture,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Drawer(
              child: Center(child: CircularProgressIndicator()));
        }

        final user = snapshot.data!['user'] as UserModel;

        return Drawer(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              UserAccountsDrawerHeader(
                accountName: Text(user.name),
                accountEmail: Text(user.email),
                currentAccountPicture: Image.network(user.profilePictureUrl),
                decoration: BoxDecoration(
                  color: AppColors.primaryColor,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.person),
                title: const Text('Profile'),
                onTap: () {
                  Navigator.pop(context); // Close the drawer
                  // Navigate to profile page
                },
              ),
              ListTile(
                leading: const Icon(Icons.settings),
                title: const Text('Settings'),
                onTap: () {
                  Navigator.pop(context);
                  // Add settings navigation here
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Sign Out'),
                onTap: () {
                  Navigator.pop(context);
                  _signOut(context);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // Sign out
  Future<void> _signOut(BuildContext context) async {
    try {
      await AuthService().signOut();
      if (mounted) {
        GoRouter.of(context).go("/signin");
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Sign out successfully")));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to sign out: $e')),
        );
      }
    }
  }

  Widget _buildStatCard(String label, int value, IconData icon) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.whiteColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: AppColors.primaryColor, size: 22),
            const SizedBox(height: 8),
            Text("$value",
                style: AppTextStyle.headline2
                    .copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(label,
                style: AppTextStyle.bodyText2
                    .copyWith(color: AppColors.greyColor)),
          ],
        ),
      ),
    );
  }
}
