import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/task_time_entry.dart';
import '../models/work_review.dart';

class TaskTimeService {
  const TaskTimeService(this.db);
  final FirebaseFirestore db;

  Stream<List<TaskTimeEntry>> watch({
    String? departmentId,
    String? employeeId,
  }) {
    Query<Map<String, dynamic>> query = db.collection('taskTimeEntries');
    if (departmentId != null)
      query = query.where('departmentId', isEqualTo: departmentId);
    if (employeeId != null)
      query = query.where('employeeId', isEqualTo: employeeId);
    return query.snapshots().map(
      (snapshot) => snapshot.docs
          .map((doc) => TaskTimeEntry.fromMap(doc.id, doc.data()))
          .toList(),
    );
  }

  Future<void> start(String projectId, String taskId, String employeeId) async {
    final task = db
        .collection('projects')
        .doc(projectId)
        .collection('tasks')
        .doc(taskId);
    final timer = db.collection('taskTimers').doc(employeeId);
    final entry = db.collection('taskTimeEntries').doc();
    await db.runTransaction((transaction) async {
      final target = (await transaction.get(task)).data();
      final lock = (await transaction.get(timer)).data();
      if (target == null) throw StateError('This task no longer exists.');
      if (target['assignedUserId'] != employeeId)
        throw StateError('You can only start tasks assigned to you.');
      if (target['status'] == 'Completed')
        throw StateError('Reopen this task before starting it.');
      if (ReviewState.read(target['reviewStatus'])?.pending == true) {
        throw StateError('This task is waiting for review.');
      }
      final departmentId = target['departmentId'];
      if (departmentId is! String)
        throw StateError(
          'Assign this task to a department before tracking time.',
        );
      if (lock?['projectId'] == projectId &&
          lock?['taskId'] == taskId &&
          target['activeSessionId'] == lock?['sessionId'])
        return;
      if (target['activeSessionId'] != null)
        throw StateError('This task already has a running timer.');
      void Function()? stopPrevious;
      if (lock != null) {
        final previousTask = db
            .collection('projects')
            .doc(lock['projectId'] as String)
            .collection('tasks')
            .doc(lock['taskId'] as String);
        final previous = (await transaction.get(previousTask)).data();
        stopPrevious = await prepareStop(
          transaction,
          previousTask,
          previous,
          releaseLock: false,
        );
      }
      stopPrevious?.call();
      transaction.set(entry, {
        'projectId': projectId,
        'taskId': taskId,
        'employeeId': employeeId,
        'departmentId': departmentId,
        'startedAt': FieldValue.serverTimestamp(),
        'endedAt': null,
      });
      transaction.set(timer, {
        'projectId': projectId,
        'taskId': taskId,
        'sessionId': entry.id,
        'departmentId': departmentId,
      });
      transaction.update(task, {
        'status': 'Ongoing',
        'actualEndDate': null,
        if (target['actualStartDate'] == null)
          'actualStartDate': FieldValue.serverTimestamp(),
        'timeTrackingStarted': true,
        'activeSessionId': entry.id,
        'activeTimerUserId': employeeId,
        'lastUpdated': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Read all dependent documents before invoking the returned write closure.
  Future<void Function()> prepareStop(
    Transaction transaction,
    DocumentReference<Map<String, dynamic>> task,
    Map<String, dynamic>? data, {
    bool releaseLock = true,
    bool clearTask = true,
  }) async {
    final sessionId = data?['activeSessionId'];
    final uid = data?['activeTimerUserId'];
    if (sessionId is! String || uid is! String) return () {};
    final entry = db.collection('taskTimeEntries').doc(sessionId);
    final timer = db.collection('taskTimers').doc(uid);
    final record = (await transaction.get(entry)).data();
    final lock = (await transaction.get(timer)).data();
    return () {
      if (record != null && record['endedAt'] == null) {
        transaction.update(entry, {'endedAt': FieldValue.serverTimestamp()});
      }
      if (releaseLock && lock?['sessionId'] == sessionId)
        transaction.delete(timer);
      if (clearTask && data != null)
        transaction.update(task, {
          'activeSessionId': null,
          'activeTimerUserId': null,
          'lastUpdated': FieldValue.serverTimestamp(),
        });
    };
  }

  Future<void> pause(String projectId, String taskId) async {
    final task = db
        .collection('projects')
        .doc(projectId)
        .collection('tasks')
        .doc(taskId);
    await db.runTransaction((transaction) async {
      final data = (await transaction.get(task)).data();
      if (data == null) throw StateError('This task no longer exists.');
      final stop = await prepareStop(transaction, task, data);
      stop();
    });
  }
}
