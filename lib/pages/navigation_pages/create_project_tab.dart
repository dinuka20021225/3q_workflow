import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/add_task_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/edit_task_page.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:provider/provider.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/widgets/custom_button.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:_3q_workflow/widgets/function.dart';
import 'package:_3q_workflow/widgets/small_button.dart';
import 'package:_3q_workflow/widgets/user_avatar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class CreateProjectTab extends StatefulWidget {
  const CreateProjectTab({super.key});

  @override
  State<CreateProjectTab> createState() => _CreateProjectTabState();
}

class _CreateProjectTabState extends State<CreateProjectTab>
    with AutomaticKeepAliveClientMixin<CreateProjectTab> {
  @override
  bool get wantKeepAlive => true;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _projectNameController = TextEditingController();
  final TextEditingController _projectDescriptionController =
      TextEditingController();
  late final ProjectService _projectService = ProjectService();
  List<TaskModel> _tasks = [];
  bool _isLoading = false;
  String? _selectedDepartment;
  late final _departments = context
      .read<HomeDataProvider>()
      .workspace!
      .departments
      .orderBy('name')
      .snapshots();

  Future<void> _createProject() async {
    if (_isLoading) return;
    if (_formKey.currentState!.validate()) {
      if (_tasks.isEmpty) {
        UtilsFunctions().showSnackBar(context, "Please add at least one task");
        return;
      }

      setState(() => _isLoading = true);

      try {
        final data = context.read<HomeDataProvider>();
        final userModel = data.user;
        if (userModel == null || !data.isAdmin) {
          throw Exception('User not found');
        }

        final project = ProjectModel(
          projectName: _projectNameController.text.trim(),
          projectDescription: _projectDescriptionController.text.trim(),
          createdById: userModel.id,
          createdByName: userModel.name,
        );

        final department = data.isOwner
            ? _selectedDepartment
            : data.departmentId;
        if (data.workspace != null && department == null) {
          throw StateError('Choose a department.');
        }
        await _projectService.createProjectWithTasks(
          project,
          userModel,
          List.of(_tasks),
          departmentId: department,
        );

        if (mounted) {
          UtilsFunctions().showSnackBar(
            context,
            "Project created successfully!",
          );

          _projectNameController.clear();
          _projectDescriptionController.clear();
          setState(() => _tasks.clear());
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
    super.build(context);
    final data = context.watch<HomeDataProvider>();
    final departmentId = data.isOwner ? _selectedDepartment : data.departmentId;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(15),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (data.isOwner)
                StreamBuilder(
                  stream: _departments,
                  builder: (context, snapshot) {
                    final docs = (snapshot.data?.docs ?? []).where(
                      (doc) => doc.data()['archived'] != true,
                    );
                    return DropdownButtonFormField<String>(
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Department',
                      ),
                      items: [
                        for (final dept in docs)
                          DropdownMenuItem(
                            value: dept.id,
                            child: Text(
                              dept.data()['name'] as String,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _tasks.isNotEmpty
                          ? null
                          : (id) => setState(() => _selectedDepartment = id),
                      validator: (id) =>
                          id == null ? 'Choose a department' : null,
                    );
                  },
                ),
              CustomTextFormField(
                controller: _projectNameController,
                label: "Project Name",
                hintText: "Facebook Post...",
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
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
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a project description';
                  }
                  return null;
                },
                obscureText: false,
                keyboardType: TextInputType.text,
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text("Tasks", style: AppTextStyle.headline2),
                  SmallButton(
                    text: "Add Task",
                    onPressed: () async {
                      if (data.workspace != null && departmentId == null) {
                        UtilsFunctions().showSnackBar(
                          context,
                          'Choose a department before adding a task.',
                        );
                        return;
                      }
                      final result = await Navigator.push<TaskModel>(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              AddTaskPage(departmentId: departmentId),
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
                        color: AppColors.greyColor.withValues(alpha: 0.1),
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
                        final assignee = data.userById(task.assignedUserId);
                        return GestureDetector(
                          onTap: () async {
                            final updatedTask = await Navigator.push<TaskModel>(
                              context,
                              MaterialPageRoute(
                                builder: (context) => EditTaskPage(
                                  task: task,
                                  departmentId: departmentId,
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
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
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
                                    UserAvatar(
                                      userId: task.assignedUserId,
                                      name:
                                          assignee?.name ??
                                          task.assignedUserName ??
                                          '',
                                      firstName: assignee?.firstName,
                                      lastName: assignee?.lastName,
                                      radius: 15,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        assignee?.name ??
                                            task.assignedUserName ??
                                            'Unassigned',
                                        style: AppTextStyle.bodyText2,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(task.title, style: AppTextStyle.headline3),
                                const SizedBox(height: 5),
                                Text(
                                  "${_formatDate(task.startDate)} - ${_formatDate(task.endDate)}",
                                  style: AppTextStyle.bodyText2,
                                ),
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: IconButton(
                                    icon: const Icon(
                                      Icons.delete,
                                      color: Colors.red,
                                    ),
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
    );
  }

  String _formatDate(DateTime date) {
    return "${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}";
  }
}
