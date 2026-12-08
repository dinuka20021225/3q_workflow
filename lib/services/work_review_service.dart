import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/project_stage.dart';
import '../models/work_review.dart';
import 'project_write_snapshot.dart';
import 'task_completion_service.dart';
import 'task_time_service.dart';

class WorkReviewService {
  const WorkReviewService(this.db);

  final FirebaseFirestore db;

  DocumentReference<Map<String, dynamic>> _project(String id) =>
      db.collection('projects').doc(id);

  CollectionReference<Map<String, dynamic>> _events(
    String projectId, {
    String? taskId,
  }) {
    final project = _project(projectId);
    final target = taskId == null
        ? project
        : project.collection('tasks').doc(taskId);
    return target.collection('reviewEvents');
  }

  Stream<List<ReviewEvent>> history(String projectId, {String? taskId}) {
    return _events(projectId, taskId: taskId)
        .orderBy('at', descending: true)
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              if (ReviewEvent.read(doc.data()) case final event?) event,
          ],
        );
  }

  Future<Map<(String, String), EmployeeTaskReview>> employeeTaskReviews({
    required Iterable<(String, String)> tasks,
    required String employeeId,
    required DateTime start,
    required DateTime end,
  }) async {
    final results = await Future.wait(
      tasks.map((key) async {
        final (projectId, taskId) = key;
        final snapshot = await _events(
          projectId,
          taskId: taskId,
        ).where('at', isLessThan: end).orderBy('at').get();
        final review = EmployeeTaskReview(
          events: [
            for (final doc in snapshot.docs)
              if (ReviewEvent.read(doc.data()) case final event?) event,
          ],
          employeeId: employeeId,
          dayStart: start,
          dayEnd: end,
        );
        return review.events.isEmpty ? null : MapEntry(key, review);
      }),
    );
    return Map.fromEntries(results.nonNulls);
  }

  Future<void> apply({
    required String projectId,
    String? taskId,
    required String actorId,
    required String? expectedEventId,
    required ReviewAction action,
    String? comment,
  }) async {
    final reason = comment?.trim();
    if (action == ReviewAction.requestChanges &&
        (reason == null || reason.isEmpty || reason.length > 1000)) {
      throw StateError('Enter a comment of up to 1,000 characters.');
    }
    final project = _project(projectId);
    final target = taskId == null
        ? project
        : project.collection('tasks').doc(taskId);
    final event = target.collection('reviewEvents').doc();

    await db.runTransaction((transaction) async {
      final projectSnapshot = taskId == null
          ? await readProjectForWrite(transaction, project)
          : null;
      final projectData =
          projectSnapshot?.project ?? (await transaction.get(project)).data();
      final data = taskId == null
          ? projectData
          : (await transaction.get(target)).data();
      if (projectData == null || data == null) {
        throw StateError('This item is no longer available.');
      }
      if (data['reviewEventId'] != expectedEventId) {
        throw StateError(
          'The review changed. Open the latest version and try again.',
        );
      }
      final departmentId = projectData['departmentId'];
      if (departmentId is! String)
        throw StateError('This item needs a department.');
      final owner =
          (await transaction.get(db.doc('workspace/ownership')))
              .data()?['ownerUid'] ==
          actorId;
      final head =
          (await transaction.get(
            db.collection('departments').doc(departmentId),
          )).data()?['headUid'] ==
          actorId;
      final state = ReviewState.read(data['reviewStatus']);
      final responsibleId = taskId == null
          ? data['createdById']
          : data['assignedUserId'];
      if (taskId != null &&
          (ReviewState.read(projectData['reviewStatus'])?.pending == true ||
              projectData['reviewStatus'] == ReviewState.approved.name)) {
        throw StateError('This project is locked for review.');
      }

      late final ReviewState next;
      late final ReviewEventType eventType;
      switch (action) {
        case ReviewAction.submit:
          if (actorId != responsibleId && !(taskId == null && owner)) {
            throw StateError(
              'Only the person responsible can submit this work.',
            );
          }
          if (state != null && state != ReviewState.changesRequested) {
            throw StateError('This work has already been submitted.');
          }
          if (taskId != null && data['status'] != 'Ongoing') {
            throw StateError('Start this task before submitting it.');
          }
          if (projectSnapshot != null) {
            if (projectSnapshot.stage == ProjectStage.finished) {
              throw StateError('This project is already finished.');
            }
            if (projectSnapshot.tasks.isEmpty ||
                projectSnapshot.tasks.values.any(
                  (task) => task['status'] != 'Completed',
                )) {
              throw StateError(
                'All tasks must be approved before submitting this project.',
              );
            }
          }
          next = head || owner
              ? ReviewState.ownerPending
              : ReviewState.headPending;
          eventType = ReviewEventType.submitted;
        case ReviewAction.approve:
        case ReviewAction.requestChanges:
          final headCanReview =
              head &&
              state == ReviewState.headPending &&
              actorId != responsibleId;
          final ownerCanReview =
              owner &&
              (state == ReviewState.ownerPending ||
                  (taskId != null && state == ReviewState.headPending));
          if (!headCanReview && !ownerCanReview) {
            throw StateError('This review is no longer available to you.');
          }
          if (action == ReviewAction.requestChanges) {
            next = ReviewState.changesRequested;
            eventType = ReviewEventType.changesRequested;
          } else if (ownerCanReview) {
            if (projectSnapshot != null &&
                (projectSnapshot.tasks.isEmpty ||
                    projectSnapshot.tasks.values.any(
                      (task) => task['status'] != 'Completed',
                    ))) {
              throw StateError(
                'All tasks must be approved before approving this project.',
              );
            }
            next = ReviewState.approved;
            eventType = state == ReviewState.headPending
                ? ReviewEventType.ownerApprovedDirectly
                : ReviewEventType.ownerApproved;
          } else {
            next = ReviewState.ownerPending;
            eventType = ReviewEventType.headApproved;
          }
      }

      final submitTask = taskId != null && action == ReviewAction.submit;
      final approveTask = taskId != null && next == ReviewState.approved;
      if (submitTask) {
        final stop = await TaskTimeService(db)
            .prepareStop(transaction, target, data, clearTask: false);
        stop();
      }
      final completion = approveTask
          ? TaskCompletionService(db).record(transaction, target, data)
          : null;
      transaction.set(event, {
        'action': eventType.name,
        'actorId': actorId,
        'at': FieldValue.serverTimestamp(),
        'comment': action == ReviewAction.requestChanges ? reason : null,
      });
      transaction.update(target, {
        'reviewStatus': next.name,
        'reviewEventId': event.id,
        if (taskId != null) 'lastUpdated': FieldValue.serverTimestamp(),
        if (taskId == null) 'updatedAt': FieldValue.serverTimestamp(),
        if (submitTask) ...{'activeSessionId': null, 'activeTimerUserId': null},
        if (approveTask) ...{
          'status': 'Completed',
          'actualEndDate': FieldValue.serverTimestamp(),
          'completionEventId': completion,
        },
        if (taskId == null) ...{
          'reviewRequired': true,
          'isCompleted': next == ReviewState.approved,
          'completedDate': next == ReviewState.approved
              ? FieldValue.serverTimestamp()
              : null,
        },
      });
    });
  }
}
