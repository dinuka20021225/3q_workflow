import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/services/user_service.dart';
import 'package:_3q_workflow/widgets/progress_card.dart';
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
  UserModel? _currentUser;
  bool _isLoading = true;

  int _pendingTasks = 0;
  int _completedTasks = 0;
  int _projectCount = 0;
  int _userCount = 0;

  List<Map<String, dynamic>> _ongoingProjectsWithTasks = [];

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    try {
      final user = await AuthService().getCurrentUserModel();
      final projects = await ProjectService().getAllProjects();
      final tasks = await TaskService().getAllTasks();
      final users = await UserService().getAllUsers();

      final pending = tasks.where((t) => t.status == 'Pending').length;
      final completed = tasks.where((t) => t.status == 'Completed').length;

      List<Map<String, dynamic>> ongoingData = [];
      for (final project in projects) {
        final taskList =
            await TaskService().getTasksForProject(project.id!).first;
        if (taskList.isEmpty) continue;

        final completedCount =
            taskList.where((task) => task.status == "Completed").length;
        final completion = completedCount / taskList.length;

        if (completion < 1.0) {
          ongoingData.add({
            'project': project,
            'tasks': taskList,
          });
        }
      }

      setState(() {
        _currentUser = user;
        _isLoading = false;
        _projectCount = projects.length;
        _pendingTasks = pending;
        _completedTasks = completed;
        _userCount = users.length;
        _ongoingProjectsWithTasks = ongoingData;
      });
    } catch (e) {
      print("Error loading user: $e");
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primaryColor),
              )
            : SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => GoRouter.of(context).push('/signout'),
                            child: CircleAvatar(
                              radius: 40,
                              backgroundImage:
                                  _currentUser?.profilePictureUrl.isNotEmpty ==
                                          true
                                      ? NetworkImage(
                                          _currentUser!.profilePictureUrl)
                                      : null,
                              backgroundColor:
                                  AppColors.greyColor.withOpacity(0.2),
                              child: _currentUser?.profilePictureUrl.isEmpty ==
                                      true
                                  ? Icon(Icons.person,
                                      size: 40, color: AppColors.primaryColor)
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 20),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Hi, ${_currentUser?.name ?? 'User'}",
                                  style: AppTextStyle.headline1),
                              const SizedBox(height: 5),
                              Text("Welcome to 3Q Workflow",
                                  style: AppTextStyle.bodyText1),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          ProgressCard(
                            mainColor: AppColors.primaryColor,
                            secondaryColor: AppColors.darkPrimaryColor,
                            icon: FontAwesomeIcons.solidClock,
                            title: "Pending",
                            subtitle: "$_pendingTasks",
                          ),
                          ProgressCard(
                            mainColor: AppColors.blueColor,
                            secondaryColor: AppColors.darkBlueColor,
                            icon: FontAwesomeIcons.diagramProject,
                            title: "Project",
                            subtitle: "$_projectCount",
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          ProgressCard(
                            mainColor: AppColors.greenColor,
                            secondaryColor: AppColors.darkGreenColor,
                            icon: FontAwesomeIcons.clipboardCheck,
                            title: "Finished",
                            subtitle: "$_completedTasks",
                          ),
                          ProgressCard(
                            mainColor: AppColors.yellowColor,
                            secondaryColor: AppColors.darkYellowColor,
                            icon: FontAwesomeIcons.solidUser,
                            title: "Users",
                            subtitle: "$_userCount",
                          ),
                        ],
                      ),
                      const SizedBox(height: 30),
                      Text("Recent projects", style: AppTextStyle.headline3),
                      const SizedBox(height: 10),
                      _ongoingProjectsWithTasks.isEmpty
                          ? Center(
                              child: Text(
                                "No ongoing projects",
                                style: AppTextStyle.bodyText2
                                    .copyWith(color: AppColors.greyColor),
                              ),
                            )
                          : SizedBox(
                              height: MediaQuery.of(context).size.height * 0.4,
                              child: ListView.builder(
                                itemCount: _ongoingProjectsWithTasks.length,
                                shrinkWrap: true,
                                itemBuilder: (context, index) {
                                  final data = _ongoingProjectsWithTasks[index];
                                  final project =
                                      data['project'] as ProjectModel;
                                  final tasks =
                                      data['tasks'] as List<TaskModel>;

                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 15),
                                    child: ProjectCard(
                                      project: project,
                                      tasks: tasks,
                                      isAdmin:
                                          false, // No delete functionality in home page
                                      onTap: () => context
                                          .push('/projectDetail', extra: {
                                        'project': project,
                                        'task': null,
                                      }),
                                    ),
                                  );
                                },
                              ),
                            ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
