import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/add_task_page.dart';
import 'package:_3q_workflow/widgets/custom_button.dart';
import 'package:_3q_workflow/widgets/custom_text_button.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:_3q_workflow/widgets/small_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:calendar_date_picker2/calendar_date_picker2.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class EditTaskPage extends StatefulWidget {
  final TaskModel? task;
  const EditTaskPage({super.key, this.task, required String projectId});

  @override
  State<EditTaskPage> createState() => _EditTaskPageState();
}

class _EditTaskPageState extends State<EditTaskPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _timeController = TextEditingController();
  final TextEditingController _taskController = TextEditingController();

  List<DateTime?> _selectedDates = [];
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
      _selectedDates = [task.startDate, task.endDate];
      _timeController.text =
          "${_formatDate(task.startDate)} - ${_formatDate(task.endDate)}";

      if (task.assignedUserId != null) {
        _assignedUser = UserModel(
          id: task.assignedUserId!,
          name: task.assignedUserName ?? '',
          profilePictureUrl: task.assignedUserImage ?? '',
          email: '',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
      }
    }
  }

  @override
  void dispose() {
    _timeController.dispose();
    _taskController.dispose();
    super.dispose();
  }

  Future<void> _selectDateRange(BuildContext context) async {
    final results = await showCalendarDatePicker2Dialog(
      context: context,
      config: CalendarDatePicker2WithActionButtonsConfig(
        calendarType: CalendarDatePicker2Type.range,
      ),
      dialogSize: const Size(325, 400),
      value: _selectedDates,
      borderRadius: BorderRadius.circular(15),
    );

    if (mounted &&
        results != null &&
        results.length == 2 &&
        results.every((date) => date != null)) {
      setState(() {
        _selectedDates = results;
        _timeController.text =
            "${_formatDate(_selectedDates[0]!)} - ${_formatDate(_selectedDates[1]!)}";
      });
    }
  }

  Future<void> _selectUser(BuildContext context) async {
    final result = await showDialog<UserModel>(
      context: context,
      builder: (context) => const UserSelectionDialog(),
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
    if (_taskTitles.isEmpty ||
        _selectedDates.length != 2 ||
        _selectedDates.any((date) => date == null))
      return null;
    if (_selectedDates[1]!.isBefore(_selectedDates[0]!)) return null;

    return TaskModel(
      id: widget.task?.id,
      status: widget.task?.status ?? 'Not Started',
      actualEndDate: widget.task?.actualEndDate,
      title: _taskTitles.join(", "),
      startDate: _selectedDates[0]!,
      endDate: _selectedDates[1]!,
      assignedUserId: _assignedUser?.id,
      assignedUserName: _assignedUser?.name,
      assignedUserImage: _assignedUser?.profilePictureUrl,
    );
  }

  void _onSave() {
    if (_formKey.currentState!.validate()) {
      final task = _createTaskModel();
      if (task != null) {
        Navigator.of(context).pop(task);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please add at least one task and select a valid date range',
            ),
          ),
        );
      }
    }
  }

  String _formatDate(DateTime date) {
    return "${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      appBar: AppBar(
        backgroundColor: AppColors.whiteColor,
        foregroundColor: AppColors.blackColor,
        surfaceTintColor: AppColors.whiteColor,
        title: Text("Edit Task", style: AppTextStyle.headline2),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(15),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => _selectDateRange(context),
                  child: AbsorbPointer(
                    child: CustomTextFormField(
                      controller: _timeController,
                      label: "Time Period",
                      hintText: "Select date range",
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please select a date range';
                        }
                        return null;
                      },
                      obscureText: false,
                      keyboardType: TextInputType.datetime,
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    SizedBox(
                      width: MediaQuery.of(context).size.width * 0.43,
                      child: SmallButton(
                        text: "Assign User",
                        onPressed: () => _selectUser(context),
                        icon: FontAwesomeIcons.user,
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (_assignedUser != null)
                      Expanded(
                        child: Text(
                          _assignedUser!.name,
                          style: AppTextStyle.bodyText1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: AppColors.whiteColor,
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
                            color: AppColors.greyColor.withValues(alpha: 0.1),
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
                                color: AppColors.greyColor.withValues(
                                  alpha: 0.1,
                                ),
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
