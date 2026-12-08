import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/add_task_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/edit_task_page.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:_3q_workflow/widgets/department_setup_prompt.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/widgets/function.dart';
import 'package:_3q_workflow/widgets/project_form.dart';
import 'package:material_ui/material_ui.dart';

import '../../widgets/loading_status.dart';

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
  late final ProjectService _projectService = ProjectService(
    firestore: context.read<HomeDataProvider>().workspace?.db,
  );
  List<TaskModel> _tasks = [];
  bool _isLoading = false;
  bool _isUrgent = false;
  DateTime? _deadlineAt;
  String? _selectedDepartment;

  Future<void> _createDepartment() async {
    final id = await context.push<String>('/departments/new');
    if (id != null && mounted && _tasks.isEmpty) {
      setState(() => _selectedDepartment = id);
    }
  }

  Future<void> _changeTask(String? departmentId, {int? index}) async {
    if (context.read<HomeDataProvider>().workspace != null &&
        departmentId == null) {
      UtilsFunctions().showSnackBar(
        context,
        'Choose a department before adding a task.',
      );
      return;
    }
    final result = await Navigator.push<TaskModel>(
      context,
      MaterialPageRoute(
        builder: (_) => index == null
            ? AddTaskPage(
                departmentId: departmentId,
                projectDeadline: _deadlineAt,
              )
            : EditTaskPage(
                task: _tasks[index],
                departmentId: departmentId,
                projectDeadline: _deadlineAt,
              ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (index == null) {
        _tasks.add(result);
      } else {
        _tasks[index] = result;
      }
    });
  }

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
          reviewRequired: true,
          projectDescription: _projectDescriptionController.text.trim(),
          createdById: userModel.id,
          createdByName: userModel.name,
          isUrgent: _isUrgent,
          deadlineAt: _deadlineAt,
        );

        final department = data.isOwner
            ? _selectedDepartment
            : data.departmentId;
        if (data.workspace != null &&
            (department == null ||
                (data.isOwner &&
                    !data.departmentLabels.containsKey(department)))) {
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
          setState(() {
            _tasks.clear();
            _isUrgent = false;
            _deadlineAt = null;
          });
        }
      } catch (e) {
        if (mounted) {
          UtilsFunctions().showSnackBar(
            context,
            e is StateError
                ? e.message.toString()
                : 'Failed to create project: $e',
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
    final departments = data.departmentLabels;
    if (data.isOwner) {
      if (data.departmentsError != null) {
        return Center(
          child: TextButton(
            onPressed: data.retryDepartments,
            child: const Text('Retry loading departments'),
          ),
        );
      }
      if (data.departmentsLoading) {
        return const LoadingStatus('Loading departments…');
      }
      if (departments.isEmpty) {
        return DepartmentSetupPrompt(
          title: 'Create your first department',
          description:
              'A department is required before you can create a project.',
          onCreate: _createDepartment,
        );
      }
    }
    final departmentId = data.isOwner
        ? departments.containsKey(_selectedDepartment)
              ? _selectedDepartment
              : null
        : data.departmentId;
    final departmentOptions = departments.entries.toList()
      ..sort((a, b) => a.value.name.compareTo(b.value.name));
    return ProjectForm(
      formKey: _formKey,
      name: _projectNameController,
      description: _projectDescriptionController,
      urgent: _isUrgent,
      deadlineAt: _deadlineAt,
      onDeadlineChanged: (deadline) => setState(() => _deadlineAt = deadline),
      tasks: _tasks,
      saving: _isLoading,
      submitLabel: 'Create Project',
      departmentField: data.isOwner
          ? DropdownButtonFormField<String>(
              initialValue: departmentId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Department'),
              items: [
                for (final department in departmentOptions)
                  DropdownMenuItem(
                    value: department.key,
                    child: Text(
                      department.value.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _tasks.isNotEmpty || _isLoading
                  ? null
                  : (id) => setState(() => _selectedDepartment = id),
              validator: (id) => id == null ? 'Choose a department' : null,
            )
          : null,
      onUrgencyChanged: (urgent) => setState(() => _isUrgent = urgent),
      onAddTask: () => _changeTask(departmentId),
      onEditTask: (index) => _changeTask(departmentId, index: index),
      onRemoveTask: (index) => setState(() => _tasks.removeAt(index)),
      onSubmit: _createProject,
    );
  }
}
