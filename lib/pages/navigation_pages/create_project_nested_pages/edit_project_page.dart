import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/project_model.dart';
import '../../../models/project_stage.dart';
import '../../../models/task_model.dart';
import '../../../provider/home_data_provider.dart';
import '../../../services/project_service.dart';
import '../../../services/task_service.dart';
import '../../../widgets/loading_status.dart';
import '../../../widgets/project_form.dart';
import 'add_task_page.dart';
import 'edit_task_page.dart';

class EditProjectPage extends StatefulWidget {
  const EditProjectPage({super.key, required this.project});

  final ProjectModel project;

  @override
  State<EditProjectPage> createState() => _EditProjectPageState();
}

class _EditProjectPageState extends State<EditProjectPage> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.project.projectName);
  late final _description = TextEditingController(
    text: widget.project.projectDescription,
  );
  late bool _urgent = widget.project.isUrgent;
  late DateTime? _deadlineAt = widget.project.deadlineAt;
  late Future<List<TaskModel>> _loading = _loadTasks();
  List<TaskModel>? _draft;
  final _removed = <(int, TaskModel)>[];
  bool _saving = false;
  String? _error;

  Future<List<TaskModel>> _loadTasks() {
    final session = context.read<HomeDataProvider>();
    return TaskService(firestore: session.workspace?.db)
        .getTasksOnce(widget.project.id!);
  }

  Future<void> _changeTask(List<TaskModel> tasks, {int? index}) async {
    final departmentId = widget.project.departmentId;
    if (index != null) {
      final task = tasks[index];
      final original = context
          .read<HomeDataProvider>()
          .tasksFor(widget.project.id)
          .where((item) => item.id == task.id)
          .firstOrNull;
      if (original?.reviewLocked == true) return;
    }
    final result = await Navigator.of(context).push<TaskModel>(
      MaterialPageRoute(
        builder: (_) => index == null
            ? AddTaskPage(
                departmentId: departmentId,
                allowSelfAssignment: true,
                projectDeadline: _deadlineAt,
              )
            : EditTaskPage(
                task: tasks[index],
                departmentId: departmentId,
                allowSelfAssignment: true,
                projectDeadline: _deadlineAt,
              ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (index == null) {
        tasks.add(result);
      } else {
        tasks[index] = result;
      }
    });
  }

  void _removeTask(List<TaskModel> tasks, int index) {
    setState(() => _removed.add((index, tasks.removeAt(index))));
  }

  void _undoRemove(List<TaskModel> tasks) {
    setState(() {
      final (index, task) = _removed.removeLast();
      tasks.insert(index.clamp(0, tasks.length), task);
    });
  }

  Future<void> _save(
    List<TaskModel> originalTasks,
    List<TaskModel> draft,
  ) async {
    if (_saving || _form.currentState?.validate() != true) return;
    final session = context.read<HomeDataProvider>();
    if (!session.canEditProject(widget.project)) {
      setState(() => _error = 'You can no longer edit this project.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ProjectService(firestore: session.workspace?.db).saveProjectEdits(
        original: widget.project,
        name: _name.text,
        description: _description.text,
        isUrgent: _urgent,
        deadlineAt: _deadlineAt,
        clearDeadline: _deadlineAt == null,
        originalTasks: originalTasks,
        tasks: List.of(draft),
        updateCompletion: session.canManageProject(widget.project),
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted)
        setState(() {
          _error = error is StateError
              ? error.message.toString()
              : 'Could not save your changes. Try again.';
        });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    if (session.accessError != null || session.projectsError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit project')),
        body: Center(
          child: TextButton(
            onPressed: session.retry,
            child: const Text('Retry loading project'),
          ),
        ),
      );
    }
    if (session.projectsLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit project')),
        body: const LoadingStatus('Loading project…'),
      );
    }
    if (!session.canEditProject(widget.project)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit project')),
        body: const Center(child: Text('You can no longer edit this project.')),
      );
    }
    return PopScope(
      canPop: !_saving,
      child: FutureBuilder<List<TaskModel>>(
        future: _loading,
        builder: (context, snapshot) {
          final original = snapshot.data;
          final draft = original == null
              ? null
              : (_draft ??= List.of(original));
          return Scaffold(
            appBar: AppBar(title: const Text('Edit project')),
            body: snapshot.connectionState == ConnectionState.waiting
                ? const LoadingStatus('Loading project tasks…')
                : snapshot.hasError
                ? Center(
                    child: TextButton(
                      onPressed: () => setState(() => _loading = _loadTasks()),
                      child: const Text('Retry loading project tasks'),
                    ),
                  )
                : draft == null
                ? const Center(child: Text('No task data was returned.'))
                : ProjectForm(
                    formKey: _form,
                    name: _name,
                    description: _description,
                    urgent: _urgent,
                    deadlineAt: _deadlineAt,
                    onDeadlineChanged: (deadline) =>
                        setState(() => _deadlineAt = deadline),
                    tasks: draft,
                    saving: _saving,
                    submitLabel: 'Save changes',
                    departmentField: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Department',
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        suffixIcon: Icon(Icons.lock_outline, size: 18),
                        border: OutlineInputBorder(),
                      ),
                      child: Text(
                        session
                                .departmentLabels[widget.project.departmentId]
                                ?.name ??
                            (widget.project.departmentId == null
                                ? 'Unassigned'
                                : session.departmentsLoading
                                ? 'Loading department…'
                                : 'Department unavailable'),
                      ),
                    ),
                    onUrgencyChanged: (urgent) =>
                        setState(() => _urgent = urgent),
                    onAddTask: () => _changeTask(draft),
                    onEditTask: (index) => _changeTask(draft, index: index),
                    canRemoveTask: (task) {
                      if (task.id == null) return true;
                      final currentTask = session
                          .tasksFor(widget.project.id)
                          .where((item) => item.id == task.id)
                          .firstOrNull;
                      final originalTask = original!
                          .where((item) => item.id == task.id)
                          .firstOrNull;
                      return !taskHasStarted(
                        currentTask ?? originalTask ?? task,
                      );
                    },
                    onRemoveTask: (index) => _removeTask(draft, index),
                    onUndoRemove: _removed.isEmpty
                        ? null
                        : () => _undoRemove(draft),
                    onSubmit: () => _save(original!, draft),
                    error: _error,
                  ),
          );
        },
      ),
    );
  }
}
