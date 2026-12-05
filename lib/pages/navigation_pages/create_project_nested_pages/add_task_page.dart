import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/widgets/custom_button.dart';
import 'package:_3q_workflow/widgets/custom_text_button.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:_3q_workflow/widgets/function.dart';
import 'package:_3q_workflow/widgets/small_button.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:calendar_date_picker2/calendar_date_picker2.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class AddTaskPage extends StatefulWidget {
  final TaskModel? task;
  const AddTaskPage({super.key, this.task, required String projectId});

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
      title: _taskTitles.join(", "),
      startDate: _selectedDates[0]!,
      endDate: _selectedDates[1]!,
      assignedUserId: _assignedUser?.id,
      assignedUserName: _assignedUser?.name,
      assignedUserImage: _assignedUser?.profilePictureUrl,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteColor,
      appBar: AppBar(
        backgroundColor: AppColors.whiteColor,
        foregroundColor: AppColors.blackColor,
        surfaceTintColor: AppColors.whiteColor,
        title: Text("Add Task", style: AppTextStyle.headline2),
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
                    SmallButton(
                      text: "Assign User",
                      onPressed: () => _selectUser(context),
                      icon: FontAwesomeIcons.user,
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
                  padding: const EdgeInsets.all(10),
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
  const UserSelectionDialog({super.key});

  @override
  State<UserSelectionDialog> createState() => _UserSelectionDialogState();
}

class _UserSelectionDialogState extends State<UserSelectionDialog> {
  final AuthService _authService = AuthService();
  List<UserModel> _users = [];
  bool _isLoading = true;

  final TextEditingController _searchController = TextEditingController();
  List<UserModel> _filteredUsers = [];

  @override
  void initState() {
    super.initState();
    _loadUsers();
    _searchController.addListener(() {
      _filterUsers(_searchController.text);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    try {
      final currentUser = await _authService.getCurrentUserModel();
      if (currentUser != null) {
        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .get();
        final allUsers = snapshot.docs
            .map((doc) => UserModel.fromJson({...doc.data(), 'id': doc.id}))
            .where((user) => user.id != currentUser.id)
            .toList();

        if (!mounted) return;
        setState(() {
          _users = allUsers;
          _isLoading = false;
          _filteredUsers = allUsers;
        });
      } else if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      UtilsFunctions().showSnackBar(context, 'Error loading users: $e');
    }
  }

  void _filterUsers(String query) {
    final filtered = _users.where((user) {
      final nameLower = user.name.toLowerCase();
      final queryLower = query.toLowerCase();
      return nameLower.contains(queryLower);
    }).toList();

    setState(() {
      _filteredUsers = filtered;
    });
  }

  // --------- Assign User DialogBox -----------
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.whiteColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      title: const Text("Assign to User"),
      content: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.sizeOf(context).height * 0.5,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search by username...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 15,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: _filteredUsers.isEmpty
                        ? const Center(child: Text("No users found."))
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: _filteredUsers.length,
                            itemBuilder: (context, index) {
                              final user = _filteredUsers[index];
                              return ListTile(
                                leading: user.profilePictureUrl.isNotEmpty
                                    ? CircleAvatar(
                                        backgroundImage: NetworkImage(
                                          user.profilePictureUrl,
                                        ),
                                      )
                                    : const CircleAvatar(
                                        child: Icon(Icons.person),
                                      ),
                                title: Text(user.name),
                                subtitle: Text(user.email),
                                onTap: () {
                                  Navigator.of(context).pop(user);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
      actions: [
        ElevatedButton(
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.all(AppColors.primaryColor),
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: Text("Cancel", style: TextStyle(color: AppColors.whiteColor)),
        ),
      ],
    );
  }
}
