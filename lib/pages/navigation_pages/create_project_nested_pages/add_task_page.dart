import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:provider/provider.dart';
import 'package:_3q_workflow/widgets/custom_button.dart';
import 'package:_3q_workflow/widgets/custom_text_button.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:_3q_workflow/widgets/small_button.dart';
import 'package:_3q_workflow/widgets/user_avatar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:calendar_date_picker2/calendar_date_picker2.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class AddTaskPage extends StatefulWidget {
  const AddTaskPage({super.key, this.departmentId});
  final String? departmentId;

  @override
  State<AddTaskPage> createState() => _AddTaskPageState();
}

class _AddTaskPageState extends State<AddTaskPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _timeController = TextEditingController();
  final TextEditingController _taskController = TextEditingController();

  List<DateTime?> _selectedDates = [];
  List<String> _taskTitles = [];
  UserModel? _assignedUser;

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
        disableMonthPicker: true,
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
      barrierDismissible: false,
      context: context,
      builder: (context) =>
          UserSelectionDialog(departmentId: widget.departmentId),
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
      title: _taskTitles.join(", "),
      startDate: _selectedDates[0]!,
      endDate: _selectedDates[1]!,
      assignedUserId: _assignedUser?.id,
      assignedUserName: _assignedUser?.name,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Add Task", style: AppTextStyle.headline2)),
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
                      Text(_assignedUser!.name, style: AppTextStyle.bodyText1),
                    ],
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(10),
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
                          //icon: FontAwesomeIcons.plus,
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
                CustomButton(
                  text: "Add Task",
                  onPressed: () {
                    if (_formKey.currentState!.validate()) {
                      final task = _createTaskModel();
                      if (task != null) {
                        Navigator.of(context)
                            .pop(task); // This is the key change
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Please add at least one task and select dates',
                            ),
                          ),
                        );
                      }
                    }
                  },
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

class UserSelectionDialog extends StatefulWidget {
  const UserSelectionDialog({super.key, this.departmentId});
  final String? departmentId;

  @override
  State<UserSelectionDialog> createState() => _UserSelectionDialogState();
}

class _UserSelectionDialogState extends State<UserSelectionDialog> {
  String _query = '';
  late final _members = widget.departmentId == null
      ? null
      : context
            .read<HomeDataProvider>()
            .workspace
            ?.members
            .where('departmentId', isEqualTo: widget.departmentId)
            .snapshots();

  @override
  Widget build(BuildContext context) {
    final data = context.watch<HomeDataProvider>();
    final users =
        data.users
            .where(
              (user) =>
                  user.id != data.userId &&
                  (user.name.toLowerCase().contains(_query) ||
                      user.email.toLowerCase().contains(_query)),
            )
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    return StreamBuilder(
      stream: _members,
      builder: (context, snapshot) {
        final ids = snapshot.data?.docs.map((doc) => doc.id).toSet() ?? {};
        final eligibleUsers = data.workspace == null
            ? users
            : users.where((user) => ids.contains(user.id)).toList();
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480, maxHeight: 520),
            child: CustomScrollView(
              shrinkWrap: true,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Assign to User',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Cancel',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                ),
                if (data.usersLoading ||
                    snapshot.connectionState == ConnectionState.waiting)
                  const SliverToBoxAdapter(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (data.usersError != null)
                  SliverToBoxAdapter(
                    child: TextButton(
                      onPressed: data.retry,
                      child: const Text('Retry loading users'),
                    ),
                  )
                else if (snapshot.hasError)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Could not load department members. Close and reopen the picker to retry.',
                      ),
                    ),
                  )
                else ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: TextField(
                        onChanged: (query) =>
                            setState(() => _query = query.trim().toLowerCase()),
                        decoration: const InputDecoration(
                          labelText: 'Search by name or email',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ),
                  if (eligibleUsers.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No matching department members.'),
                      ),
                    )
                  else
                    SliverList.builder(
                      itemCount: eligibleUsers.length,
                      itemBuilder: (context, index) {
                        final user = eligibleUsers[index];
                        return ListTile(
                          leading: UserAvatar.forUser(user),
                          title: Text(user.name),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (data.departmentNameFor(user)
                                  case final String name)
                                Text(name),
                              Text(
                                user.email,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                          onTap: () => Navigator.of(context).pop(user),
                        );
                      },
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
