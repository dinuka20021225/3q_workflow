import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../constants/app_text_style.dart';
import '../models/task_model.dart';
import '../models/task_schedule.dart';
import '../provider/home_data_provider.dart';
import 'custom_button.dart';
import 'helper_function.dart';
import 'project_deadline_field.dart';
import 'task_date_field.dart';
import 'user_avatar.dart';
import 'loading_status.dart';

class ProjectForm extends StatelessWidget {
  const ProjectForm({
    super.key,
    required this.formKey,
    required this.name,
    required this.description,
    required this.urgent,
    required this.deadlineAt,
    required this.tasks,
    required this.saving,
    required this.submitLabel,
    required this.onUrgencyChanged,
    required this.onDeadlineChanged,
    required this.onAddTask,
    required this.onEditTask,
    required this.onRemoveTask,
    required this.onSubmit,
    this.departmentField,
    this.canRemoveTask,
    this.onUndoRemove,
    this.error,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController name;
  final TextEditingController description;
  final bool urgent;
  final DateTime? deadlineAt;
  final List<TaskModel> tasks;
  final bool saving;
  final String submitLabel;
  final ValueChanged<bool> onUrgencyChanged;
  final ValueChanged<DateTime?> onDeadlineChanged;
  final VoidCallback onAddTask;
  final ValueChanged<int> onEditTask;
  final ValueChanged<int> onRemoveTask;
  final VoidCallback onSubmit;
  final Widget? departmentField;
  final bool Function(TaskModel)? canRemoveTask;
  final VoidCallback? onUndoRemove;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    final theme = Theme.of(context);
    final conflicts = tasks
        .where((task) => !taskFitsProjectDeadline(task.endDate, deadlineAt))
        .toSet();
    final plannedFinish = deadlineAt == null
        ? plannedFinishForTasks(tasks)
        : null;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Project details', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 10),
                  if (departmentField case final field?) ...[
                    field,
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: name,
                    decoration: const InputDecoration(
                      labelText: 'Project Name',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Please enter a project name'
                        : null,
                    enabled: !saving,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: description,
                    decoration: const InputDecoration(
                      labelText: 'Project Description (optional)',
                      alignLabelWithHint: true,
                    ),
                    minLines: 2,
                    maxLines: 4,
                    enabled: !saving,
                    keyboardType: TextInputType.multiline,
                  ),
                  const SizedBox(height: 18),
                  Text('Schedule', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  ProjectDeadlineField(
                    value: deadlineAt,
                    onChanged: saving ? null : onDeadlineChanged,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Urgent project'),
                    value: urgent,
                    onChanged: saving ? null : onUrgencyChanged,
                  ),
                  const Divider(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      runSpacing: 8,
                      spacing: 12,
                      children: [
                        Text('Tasks', style: theme.textTheme.titleMedium),
                        OutlinedButton.icon(
                          onPressed: saving ? null : onAddTask,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add Task'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (plannedFinish != null) ...[
                    Text(
                      'Planned finish · ${formatProjectTimestamp(plannedFinish)}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (conflicts.isNotEmpty) ...[
                    Text(
                      'Adjust the marked tasks before saving.',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (tasks.isEmpty)
                    SizedBox(
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Text(
                            'No tasks added yet',
                            style: theme.textTheme.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    )
                  else
                    for (final (index, task) in tasks.indexed)
                      _taskCard(
                        context,
                        session,
                        index,
                        task,
                        afterDeadline: conflicts.contains(task),
                      ),
                  if (onUndoRemove != null)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: saving ? null : onUndoRemove,
                        icon: const Icon(Icons.undo),
                        label: const Text('Undo task removal'),
                      ),
                    ),
                  if (error case final message?) ...[
                    const SizedBox(height: 12),
                    Text(
                      message,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (saving)
                    const LoadingStatus('Saving project…', compact: true)
                  else
                    CustomButton(
                      text: submitLabel,
                      onPressed: conflicts.isEmpty ? onSubmit : null,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _taskCard(
    BuildContext context,
    HomeDataProvider session,
    int index,
    TaskModel task, {
    required bool afterDeadline,
  }) {
    final theme = Theme.of(context);
    final assignee = session.userById(task.assignedUserId);
    final displayName = assignee?.name ?? task.assignedUserName ?? 'Unassigned';
    final allowEdit = !saving && !task.reviewLocked;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: allowEdit ? () => onEditTask(index) : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 15, 8, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  UserAvatar(
                    userId: task.assignedUserId,
                    name: assignee?.name ?? task.assignedUserName ?? '',
                    firstName: assignee?.firstName,
                    lastName: assignee?.lastName,
                    radius: 15,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(displayName, style: AppTextStyle.bodyText2),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(task.title, style: AppTextStyle.headline3),
              const SizedBox(height: 5),
              Text(
                formatTaskDates(task.startDate, task.endDate, _formatDate),
                style: AppTextStyle.bodyText2,
              ),
              if (task.reviewLocked) Text(task.visibleStatus),
              if (afterDeadline)
                Text(
                  'Ends after the project deadline',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Edit task',
                    onPressed: allowEdit ? () => onEditTask(index) : null,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  if (canRemoveTask?.call(task) ?? true)
                    IconButton(
                      tooltip: 'Remove task',
                      onPressed: saving ? null : () => onRemoveTask(index),
                      icon: Icon(
                        Icons.delete_outline,
                        color: theme.colorScheme.error,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }
}
