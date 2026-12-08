import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/date_value.dart';
import '../models/project_stage.dart';
import '../models/task_model.dart';
import '../models/task_schedule.dart';
import '../models/work_review.dart';
import 'project_write_snapshot.dart';
import 'task_completion_service.dart';
import 'task_time_service.dart';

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
      final current = await readProjectForWrite(transaction, project);
      if (current == null) throw StateError('This project no longer exists.');
      if (current.stage == ProjectStage.finished ||
          ReviewState.read(current.project['reviewStatus'])?.pending == true)
        throw StateError('Projects are read-only during and after review.');
      if (task != null) {
        validateTaskDeadlines([task], dateValue(current.project['deadlineAt']));
      }
      final tasks = [
        for (final entry in current.tasks.entries)
          if (entry.key != taskRef.id) TaskModel.fromJson(entry.value),
      ];
      final previous = taskId == null ? null : current.tasks[taskId];
      if (taskId != null && previous == null) {
        throw StateError('This task no longer exists.');
      }
      final review = ReviewState.read(previous?['reviewStatus']);
      if (review?.pending == true || review == ReviewState.approved) {
        throw StateError('Submitted and approved tasks are read-only.');
      }
      if (delete &&
          previous != null &&
          taskHasStarted(TaskModel.fromJson(previous))) {
        throw StateError('Tasks that have started can’t be removed.');
      }
      final requestedStatus = status ?? task?.status;
      final stopTimer = await TaskTimeService(_firestore).prepareStop(
        transaction,
        taskRef,
        delete ||
                (requestedStatus != null && requestedStatus != 'Ongoing') ||
                (task != null &&
                    task.assignedUserId != previous?['assignedUserId'])
            ? previous
            : null,
        clearTask: false,
      );
      stopTimer();
      var recordedCompletion = false;
      if (delete) {
        transaction.delete(taskRef);
      } else {
        final data = <String, dynamic>{...?previous, ...?task?.toJson()};
        final nextStatus = TaskModel.normalizeStatus(
          status ?? data['status'] as String?,
        );
        data['status'] = nextStatus;
        if ((requestedStatus != null && requestedStatus != 'Ongoing') ||
            (task != null &&
                task.assignedUserId != previous?['assignedUserId'])) {
          data['activeSessionId'] = null;
          data['activeTimerUserId'] = null;
        }
        data['actualEndDate'] = nextStatus == 'Completed'
            ? data['actualEndDate'] ?? Timestamp.now()
            : null;
        final departmentId = current.project['departmentId'];
        if (departmentId != null) data['departmentId'] = departmentId;
        data['lastUpdated'] = FieldValue.serverTimestamp();
        if (nextStatus == 'Completed' &&
            previous != null &&
            TaskModel.normalizeStatus(previous['status'] as String?) !=
                'Completed') {
          final event = TaskCompletionService(_firestore)
              .record(transaction, taskRef, data);
          if (event != null) {
            recordedCompletion = true;
            data['completionEventId'] = event;
            data['actualEndDate'] = FieldValue.serverTimestamp();
          }
        }
        tasks.add(TaskModel.fromJson({...data, 'id': taskRef.id}));
        transaction.set(taskRef, data);
      }
      final completed =
          current.project['reviewRequired'] != true &&
          current.project['reviewStatus'] == null &&
          tasks.every((task) => task.review == null) &&
          tasks.isNotEmpty &&
          tasks.every((t) => t.status == 'Completed');
      transaction.update(project, {
        'isCompleted': completed,
        'completedDate': completed
            ? (recordedCompletion
                  ? FieldValue.serverTimestamp()
                  : calculateProjectCompletionDate(tasks))
            : null,
        'updatedAt': FieldValue.serverTimestamp(),
        if (current.project['startedAt'] == null &&
            (previous?['actualStartDate'] != null ||
                tasks.any((task) => task.status != 'Not Started')))
          'startedAt':
              previous?['actualStartDate'] ?? FieldValue.serverTimestamp(),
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
  }) async {
    if (!const ['Not Started', 'Ongoing', 'Completed'].contains(status)) {
      throw ArgumentError.value(status, 'status', 'Invalid task status');
    }
    if (updateProject) {
      await _writeTask(projectId, taskId: taskId, status: status);
      return;
    }
    final ref = _firestore
        .collection('projects')
        .doc(projectId)
        .collection('tasks')
        .doc(taskId);
    await _firestore.runTransaction((transaction) async {
      final previous = (await transaction.get(ref)).data();
      if (previous == null) throw StateError('This task no longer exists.');
      final review = ReviewState.read(previous['reviewStatus']);
      if (review?.pending == true || review == ReviewState.approved) {
        throw StateError('Submitted and approved tasks are read-only.');
      }
      if (TaskModel.normalizeStatus(previous['status'] as String?) ==
          'Completed') {
        final project = ref.parent.parent!;
        final current = await readProjectForWrite(transaction, project);
        if (current == null) throw StateError('This project no longer exists.');
        if (current.stage == ProjectStage.finished)
          throw StateError('Finished projects are read-only.');
      }
      final stop = await TaskTimeService(_firestore).prepareStop(
        transaction,
        ref,
        status == 'Ongoing' ? null : previous,
        clearTask: false,
      );
      stop();
      final event =
          status == 'Completed' &&
              TaskModel.normalizeStatus(previous['status'] as String?) !=
                  'Completed'
          ? TaskCompletionService(_firestore).record(transaction, ref, previous)
          : null;
      transaction.update(ref, {
        'status': status,
        'actualEndDate': status == 'Completed'
            ? (event != null
                  ? FieldValue.serverTimestamp()
                  : previous['actualEndDate'] ?? FieldValue.serverTimestamp())
            : null,
        if (event != null) 'completionEventId': event,
        if (status != 'Ongoing') 'activeSessionId': null,
        if (status != 'Ongoing') 'activeTimerUserId': null,
        'lastUpdated': FieldValue.serverTimestamp(),
      });
    });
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
