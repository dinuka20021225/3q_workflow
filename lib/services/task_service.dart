import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/task_model.dart';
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
  }) async {
    if (projectId.isEmpty) throw ArgumentError('A project is required.');
    if (taskId != null && taskId.isEmpty)
      throw ArgumentError('A task ID is required.');
    final project = _firestore.collection('projects').doc(projectId);
    final taskRef = project.collection('tasks').doc(taskId);
    return _firestore.runTransaction((transaction) async {
      final parent = await transaction.get(project);
      if (!parent.exists) throw StateError('This project no longer exists.');
      final snapshot = await project.collection('tasks').get();
      final tasks = <TaskModel>[];
      Map<String, dynamic>? previous;
      for (final doc in snapshot.docs) {
        final current = await transaction.get(doc.reference);
        if (!current.exists) continue;
        if (doc.id == taskRef.id) {
          previous = current.data();
        } else {
          tasks.add(TaskModel.fromJson({...current.data()!, 'id': doc.id}));
        }
      }
      if (taskId != null && previous == null) {
        throw StateError('This task no longer exists.');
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
  }) async {
    if (!const ['Not Started', 'Ongoing', 'Completed'].contains(status)) {
      throw ArgumentError.value(status, 'status', 'Invalid task status');
    }
    await _writeTask(projectId, taskId: taskId, status: status);
  }

  Future<void> completeTask(String projectId, String taskId) =>
      updateTaskStatus(
        projectId: projectId,
        taskId: taskId,
        status: 'Completed',
      );

  Stream<List<TaskModel>> getTasksForProject(String projectId) => _firestore
      .collection('projects')
      .doc(projectId)
      .collection('tasks')
      .snapshots()
      .map(_mapSnapshotToTasks);

  Future<List<TaskModel>> getAllTasks() async =>
      _mapSnapshotToTasks(await _firestore.collectionGroup('tasks').get());

  Future<List<TaskModel>> getTasksOnce(String projectId) async =>
      _mapSnapshotToTasks(
        await _firestore
            .collection('projects')
            .doc(projectId)
            .collection('tasks')
            .get(),
      );

  Future<List<TaskModel>> getTasksAssignedToUserInProject(
    String projectId,
    String userId,
  ) async => _mapSnapshotToTasks(
    await _firestore
        .collection('projects')
        .doc(projectId)
        .collection('tasks')
        .where('assignedUserId', isEqualTo: userId)
        .get(),
  );

  Stream<List<TaskModel>> getTasksStream() =>
      _firestore.collectionGroup('tasks').snapshots().map(_mapSnapshotToTasks);

  List<TaskModel> _mapSnapshotToTasks(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) => snapshot.docs.map(TaskModel.fromFirestore).toList();
}
