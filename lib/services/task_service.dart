import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/task_model.dart';
import 'daily_work_service.dart';
import '../widgets/helper_function.dart';

class TaskService {
  final FirebaseFirestore _firestore;

  TaskService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  /// All task mutations also update the parent. Reading the parent in the
  /// transaction serializes edits from clients using this service.
  Future<String> _writeTask(
    String projectId, {
    String? taskId,
    TaskModel? task,
    String? status,
    bool delete = false,
    ({String uid, String projectName})? dailyWorkFor,
  }) async {
    if (projectId.isEmpty) throw ArgumentError('A project is required.');
    if (taskId != null && taskId.isEmpty)
      throw ArgumentError('A task ID is required.');
    final project = _firestore.collection('projects').doc(projectId);
    final taskRef = project.collection('tasks').doc(taskId);
    return _firestore.runTransaction((transaction) async {
      final parent = await transaction.get(project);
      if (!parent.exists) throw StateError('This project no longer exists.');
      // The parent version protects the sibling snapshot from concurrent task
      // writes through this service. Read the edited document in the transaction.
      final snapshot = await project
          .collection('tasks')
          .get(const GetOptions(source: Source.server));
      final tasks = snapshot.docs
          .where((doc) => doc.id != taskRef.id)
          .map(TaskModel.fromFirestore)
          .toList();
      final previous = taskId == null
          ? null
          : (await transaction.get(taskRef)).data();
      if (taskId != null && previous == null) {
        throw StateError('This task no longer exists.');
      }
      if (status == 'Completed') {
        await _logOwnCompletion(transaction, previous, dailyWorkFor);
      }
      if (delete) {
        transaction.delete(taskRef);
      } else {
        final data = task?.toJson() ?? Map<String, dynamic>.from(previous!);
        final nextStatus = TaskModel.normalizeStatus(
          status ?? data['status'] as String?,
        );
        data['status'] = nextStatus;
        data['actualEndDate'] = nextStatus == 'Completed'
            ? data['actualEndDate'] ?? Timestamp.now()
            : null;
        final departmentId = parent.data()?['departmentId'];
        if (departmentId != null) data['departmentId'] = departmentId;
        data['lastUpdated'] = FieldValue.serverTimestamp();
        tasks.add(TaskModel.fromJson({...data, 'id': taskRef.id}));
        transaction.set(taskRef, data);
      }
      final completed =
          tasks.isNotEmpty && tasks.every((t) => t.status == 'Completed');
      transaction.update(project, {
        'isCompleted': completed,
        'completedDate': completed
            ? calculateProjectCompletionDate(tasks)
            : null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return taskRef.id;
    });
  }

  Future<String> createTask(String projectId, TaskModel task) =>
      _writeTask(projectId, task: task);

  Future<void> updateTask(
    String projectId,
    String taskId,
    TaskModel task,
  ) async {
    await _writeTask(projectId, taskId: taskId, task: task);
  }

  Future<void> deleteTask(String projectId, String taskId) async {
    await _writeTask(projectId, taskId: taskId, delete: true);
  }

  Future<void> updateTaskStatus({
    required String projectId,
    required String taskId,
    required String status,
    bool updateProject = true,
    ({String uid, String projectName})? dailyWorkFor,
  }) async {
    if (!const ['Not Started', 'Ongoing', 'Completed'].contains(status)) {
      throw ArgumentError.value(status, 'status', 'Invalid task status');
    }
    if (updateProject) {
      await _writeTask(
        projectId,
        taskId: taskId,
        status: status,
        dailyWorkFor: dailyWorkFor,
      );
      return;
    }
    final ref = _firestore
        .collection('projects')
        .doc(projectId)
        .collection('tasks')
        .doc(taskId);
    final update = {
      'status': status,
      'actualEndDate': status == 'Completed'
          ? FieldValue.serverTimestamp()
          : null,
      'lastUpdated': FieldValue.serverTimestamp(),
    };
    if (status == 'Completed' && dailyWorkFor != null) {
      await _firestore.runTransaction((transaction) async {
        final previous = (await transaction.get(ref)).data();
        await _logOwnCompletion(transaction, previous, dailyWorkFor);
        transaction.update(ref, update);
      });
    } else {
      await ref.update(update);
    }
  }

  Future<void> _logOwnCompletion(
    Transaction transaction,
    Map<String, dynamic>? task,
    ({String uid, String projectName})? person,
  ) async {
    if (person == null ||
        task == null ||
        task['assignedUserId'] != person.uid ||
        task['status'] == 'Completed' ||
        task['departmentId'] is! String)
      return;
    await DailyWorkService(_firestore).logCompletion(
      transaction,
      uid: person.uid,
      departmentId: task['departmentId'] as String,
      label: DailyWorkService.taskLabel(
        person.projectName,
        task['title'] as String? ?? '',
      ),
    );
  }

  Future<void> completeTask(String projectId, String taskId) =>
      updateTaskStatus(
        projectId: projectId,
        taskId: taskId,
        status: 'Completed',
      );

  Future<List<TaskModel>> getTasksOnce(String projectId) async =>
      _mapSnapshotToTasks(
        await _firestore
            .collection('projects')
            .doc(projectId)
            .collection('tasks')
            .get(),
      );

  Stream<Map<String, List<TaskModel>>> getTasksByProjectStream() =>
      _watchTasks(_firestore.collectionGroup('tasks'));

  Stream<Map<String, List<TaskModel>>> getTasksByProjectStreamForDepartment(
    String id,
  ) => _watchTasks(
    _firestore.collectionGroup('tasks').where('departmentId', isEqualTo: id),
  );

  Stream<Map<String, List<TaskModel>>> _watchTasks(
    Query<Map<String, dynamic>> query,
  ) => query.snapshots().map((snapshot) {
    final tasksByProject = <String, List<TaskModel>>{};
    for (final doc in snapshot.docs) {
      final project = doc.reference.parent.parent;
      if (project == null || project.parent.path != 'projects') continue;
      (tasksByProject[project.id] ??= []).add(TaskModel.fromFirestore(doc));
    }
    return tasksByProject.map(
      (projectId, tasks) => MapEntry(projectId, List.unmodifiable(tasks)),
    );
  });

  List<TaskModel> _mapSnapshotToTasks(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) => snapshot.docs.map(TaskModel.fromFirestore).toList();
}
