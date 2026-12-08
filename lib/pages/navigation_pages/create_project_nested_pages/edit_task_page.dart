import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/add_task_page.dart';
import 'package:_3q_workflow/widgets/custom_button.dart';
import 'package:_3q_workflow/widgets/custom_text_button.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:_3q_workflow/widgets/small_button.dart';
import 'package:_3q_workflow/widgets/task_date_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class EditTaskPage extends StatefulWidget {
  final TaskModel? task;
  const EditTaskPage({
    super.key,
    this.task,
    this.departmentId,
    this.allowSelfAssignment = false,
    this.projectDeadline,
  });
  final String? departmentId;
  final bool allowSelfAssignment;
  final DateTime? projectDeadline;

  @override
  State<EditTaskPage> createState() => _EditTaskPageState();
}

class _EditTaskPageState extends State<EditTaskPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _taskController = TextEditingController();

  TaskDates? _dates;
  List<String> _taskTitles = [];
  UserModel? _assignedUser;

  @override
  void initState() {
    super.initState();
    _initializeTaskData();
  }

  void _initializeTaskData() {
    final task = widget.task;
    if (task != null) {
      _taskTitles = task.title.split(', ').toList();

      if (task.assignedUserId != null) {
        _assignedUser = UserModel(
          id: task.assignedUserId!,
          name: task.assignedUserName ?? '',
          email: '',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
      }
    }
  }

  @override
  void dispose() {
    _taskController.dispose();
    super.dispose();
  }

  Future<void> _selectUser(BuildContext context) async {
    final result = await showDialog<UserModel>(
      context: context,
      builder: (context) => UserSelectionDialog(
        departmentId: widget.departmentId,
        allowSelf: widget.allowSelfAssignment,
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _assignedUser = result;
      });
    }
  }

  void _addTask() {
    if (_taskController.text.trim().isNotEmpty) {
      setState(() {
        _taskTitles.add(_taskController.text.trim());
        _taskController.clear();
      });
    }
  }

  void _clearAllTasks() {
    setState(() {
      _taskTitles.clear();
    });
  }

  TaskModel? _createTaskModel() {
    if (_taskController.text.trim().isNotEmpty) _addTask();
    final dates = _dates;
    if (_taskTitles.isEmpty || dates == null) return null;

    return TaskModel(
      id: widget.task?.id,
      status: widget.task?.status ?? 'Not Started',
      actualEndDate: widget.task?.actualEndDate,
      title: _taskTitles.join(", "),
      startDate: dates.start,
      endDate: dates.end,
      assignedUserId: _assignedUser?.id,
      assignedUserName: _assignedUser?.name,
    );
  }

  void _onSave() {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      final task = _createTaskModel();
      if (task != null) {
        Navigator.of(context).pop(task);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please add at least one task')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final task = widget.task;
    return Scaffold(
      appBar: AppBar(title: Text("Edit Task", style: AppTextStyle.headline2)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(15),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Schedule',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TaskDateField(
                  projectDeadline: widget.projectDeadline,
                  keepExistingDates: task?.id != null,
                  initialValue: task == null
                      ? null
                      : (start: task.startDate, end: task.endDate),
                  onSaved: (dates) => _dates = dates,
                ),
                const SizedBox(height: 15),
                Text(
                  'Assignment',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SmallButton(
                      text: "Assign User",
                      onPressed: () => _selectUser(context),
                      icon: FontAwesomeIcons.user,
                    ),
                    if (_assignedUser != null) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            _assignedUser!.name,
                            style: AppTextStyle.bodyText1,
                          ),
                          TextButton(
                            onPressed: () =>
                                setState(() => _assignedUser = null),
                            child: const Text('Clear assignment'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  'Task details',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: colors.surface,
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
                    children: [
                      CustomTextFormField(
                        controller: _taskController,
                        label: "Task",
                        hintText: "Enter task description",
                        obscureText: false,
                        keyboardType: TextInputType.text,
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: SmallButton(
                          text: "Add",
                          onPressed: _addTask,
                          icon: FontAwesomeIcons.plus,
                        ),
                      ),
                      const SizedBox(height: 15),
                      if (_taskTitles.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: Text(
                              "No tasks added yet",
                              style: AppTextStyle.bodyText1,
                            ),
                          ),
                        )
                      else
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _taskTitles.length,
                          itemBuilder: (context, index) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: colors.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    "${index + 1}. ",
                                    style: AppTextStyle.headline3,
                                  ),
                                  Expanded(
                                    child: Text(
                                      _taskTitles[index],
                                      style: AppTextStyle.headline3,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () {
                                      setState(() {
                                        _taskTitles.removeAt(index);
                                      });
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: CustomTextButton(
                          text: "Clear All",
                          onPressed: _clearAllTasks,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 30),
                CustomButton(text: "Save Changes", onPressed: _onSave),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
