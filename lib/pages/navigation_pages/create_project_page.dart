import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/add_task_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/edit_task_page.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/widgets/custom_button.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:_3q_workflow/widgets/function.dart';
import 'package:_3q_workflow/widgets/small_button.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';

class CreateProjectPage extends StatefulWidget {
  const CreateProjectPage({super.key});

  @override
  State<CreateProjectPage> createState() => _CreateProjectPageState();
}

class _CreateProjectPageState extends State<CreateProjectPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _projectNameController = TextEditingController();
  final TextEditingController _projectDescriptionController =
      TextEditingController();
  final ProjectService _projectService = ProjectService();
  final TaskService _taskService = TaskService();
  final AuthService _authService = AuthService();
  List<TaskModel> _tasks = [];
  bool _isLoading = false;
  bool _isAdmin = false;
  bool _authChecked = false;

  @override
  void initState() {
    super.initState();
    _checkAdminStatus();
  }

  Future<void> _checkAdminStatus() async {
    final isAdmin = await _authService.isAdmin();
    if (mounted) {
      setState(() {
        _isAdmin = isAdmin;
        _authChecked = true;
      });
    }
  }

  Future<void> _createProject() async {
    if (!_isAdmin) return;

    if (_formKey.currentState!.validate()) {
      if (_tasks.isEmpty) {
        UtilsFunctions().showSnackBar(context, "Please add at least one task");
        return;
      }

      setState(() => _isLoading = true);

      try {
        final userModel = await _authService.getCurrentUserModel();
        if (userModel == null) {
          throw Exception('User not found');
        }

        final project = ProjectModel(
          projectName: _projectNameController.text,
          projectDescription: _projectDescriptionController.text,
          createdById: userModel.id,
          createdByName: userModel.name,
        );

        final projectId =
            await _projectService.createProject(project, userModel);

        // Create all tasks for the project
        await Future.wait(
          _tasks.map((task) => _taskService.createTask(projectId, task)),
        );

        if (mounted) {
          // Show success message first
          UtilsFunctions().showSnackBar(
            context,
            "Project created successfully!",
          );

          // Then clear the form
          _projectNameController.clear();
          _projectDescriptionController.clear();
          setState(() => _tasks.clear());

          // Finally, navigate back after a short delay
          await Future.delayed(const Duration(milliseconds: 500));
          if (mounted) {
            GoRouter.of(context).go("/");
          }
        }
      } catch (e) {
        if (mounted) {
          UtilsFunctions().showSnackBar(
            context,
            "Failed to create project: ${e.toString()}",
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  void dispose() {
    _projectNameController.dispose();
    _projectDescriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_authChecked) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!_isAdmin) {
      return Scaffold(
        backgroundColor: AppColors.whiteColor,
        appBar: AppBar(
          backgroundColor: AppColors.whiteColor,
          foregroundColor: AppColors.whiteColor,
          surfaceTintColor: AppColors.whiteColor,
          title: Text("Access Denied", style: AppTextStyle.headline2),
        ),
        body: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              LottieBuilder.asset(
                "lib/assets/acces_denide.json",
                width: 150,
              ),
              Text(
                "You don't have permission to create projects.\nOnly Admin can create new projects.",
                style: AppTextStyle.bodyText1,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      appBar: AppBar(
        backgroundColor: AppColors.whiteColor,
        title: Text("Create Project", style: AppTextStyle.headline2),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(15),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Create a new project by filling out the details below.",
                  style: AppTextStyle.bodyText1,
                ),
                const SizedBox(height: 20),
                CustomTextFormField(
                  controller: _projectNameController,
                  label: "Project Name",
                  hintText: "Facebook Post...",
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter a project name';
                    }
                    return null;
                  },
                  obscureText: false,
                  keyboardType: TextInputType.text,
                ),
                const SizedBox(height: 15),
                CustomTextFormField(
                  controller: _projectDescriptionController,
                  label: "Project Description",
                  hintText: "Describe the project...",
                  maxLines: 3,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter a project description';
                    }
                    return null;
                  },
                  obscureText: false,
                  keyboardType: TextInputType.text,
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Text("Tasks", style: AppTextStyle.headline2),
                    const Spacer(),
                    SmallButton(
                      text: "Add Task",
                      onPressed: () async {
                        final result = await Navigator.push<TaskModel>(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AddTaskPage(
                              projectId: '',
                            ),
                          ),
                        );

                        if (result != null && mounted) {
                          setState(() => _tasks.add(result));
                        }
                      },
                      icon: FontAwesomeIcons.plus,
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                _tasks.isEmpty
                    ? Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.greyColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(
                            "No tasks added yet",
                            style: AppTextStyle.bodyText1,
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _tasks.length,
                        itemBuilder: (context, index) {
                          final task = _tasks[index];
                          return GestureDetector(
                            onTap: () async {
                              final updatedTask =
                                  await Navigator.push<TaskModel>(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => EditTaskPage(
                                    task: task,
                                    projectId: '',
                                  ),
                                ),
                              );

                              if (updatedTask != null && mounted) {
                                setState(() => _tasks[index] = updatedTask);
                              }
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(
                                color: AppColors.whiteColor,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 5,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      if (task.assignedUserImage != null)
                                        CircleAvatar(
                                          radius: 15,
                                          backgroundImage: NetworkImage(
                                              task.assignedUserImage!),
                                        )
                                      else
                                        const CircleAvatar(
                                          radius: 15,
                                          child: Icon(Icons.person, size: 15),
                                        ),
                                      const SizedBox(width: 10),
                                      Text(
                                        task.assignedUserName ?? 'Unassigned',
                                        style: AppTextStyle.bodyText2,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(task.title,
                                      style: AppTextStyle.headline3),
                                  const SizedBox(height: 5),
                                  Text(
                                    "${_formatDate(task.startDate)} - ${_formatDate(task.endDate)}",
                                    style: AppTextStyle.bodyText2,
                                  ),
                                  const SizedBox(height: 10),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: IconButton(
                                      icon: const Icon(Icons.delete,
                                          color: Colors.red),
                                      onPressed: () {
                                        setState(() => _tasks.removeAt(index));
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                const SizedBox(height: 30),
                _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primaryColor,
                        ),
                      )
                    : CustomButton(
                        text: "Create Project",
                        onPressed: _createProject,
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return "${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}";
  }
}
