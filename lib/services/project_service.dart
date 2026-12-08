import 'task_time_service.dart';

import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:clock/clock.dart';

import '../models/date_value.dart';
import '../models/project_model.dart';
import '../models/project_stage.dart';
import '../models/task_schedule.dart';
import '../models/work_schedule.dart';
import '../models/work_review.dart';
import 'project_write_snapshot.dart';

class ProjectService {
  final FirebaseFirestore _firestore;

  ProjectService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Commit the project and its initial tasks together, so retries cannot leave
  /// an empty project behind after a partial upload failure.
  Future<String> createProjectWithTasks(
    ProjectModel project,
    UserModel user,
    List<TaskModel> tasks, {
    String? departmentId,
  }) async {
    if (tasks.isEmpty) throw ArgumentError('Add at least one task.');
    if (tasks.length > 499)
      throw ArgumentError('A project can start with at most 499 tasks.');
    _validateNewDeadline(project.deadlineAt);
    validateTaskDeadlines(tasks, project.deadlineAt);
    final ref = _firestore.collection('projects').doc();
    final batch = _firestore.batch();
    final completed =
        !project.reviewRequired &&
        tasks.every((task) => task.status == 'Completed');
    batch.set(ref, {
      ...project
          .copyWith(
            createdById: user.id,
            createdByName: user.name,
            isCompleted: completed,
            completedDate: completed
                ? calculateProjectCompletionDate(tasks)
                : null,
          )
          .toJson(),
      'createdAt': FieldValue.serverTimestamp(),
      if (departmentId != null) 'departmentId': departmentId,
    });
    for (final task in tasks) {
      batch.set(ref.collection('tasks').doc(), {
        ...task.toJson(),
        if (departmentId != null) 'departmentId': departmentId,
      });
    }
    await batch.commit();
    return ref.id;
  }

  Stream<List<ProjectModel>> getDepartmentProjects(String id) => _firestore
      .collection('projects')
      .where('departmentId', isEqualTo: id)
      .snapshots()
      .map(_mapSnapshotToProjects);

  // Listen to all projects
  Stream<List<ProjectModel>> getProjectsStream() {
    return _firestore
        .collection('projects')
        .snapshots()
        .map(_mapSnapshotToProjects);
  }

  // Get a specific project by ID
  Future<ProjectModel> getProjectById(String projectId) async {
    try {
      final doc = await _firestore.collection('projects').doc(projectId).get();
      if (!doc.exists) throw StateError('This project no longer exists.');
      return ProjectModel.fromJson({...doc.data()!, 'id': doc.id});
    } catch (e) {
      throw Exception('Failed to get project: $e');
    }
  }

  Future<void> updateProject(
    String projectId, {
    String? name,
    String? description,
    bool? isUrgent,
  }) async {
    final title = name?.trim();
    if (title != null && title.isEmpty) {
      throw ArgumentError('Enter a project name.');
    }
    final ref = _firestore.collection('projects').doc(projectId);
    await _firestore.runTransaction((transaction) async {
      final current = await readProjectForWrite(transaction, ref);
      if (current == null) throw StateError('This project no longer exists.');
      if (current.stage == ProjectStage.finished ||
          ReviewState.read(current.project['reviewStatus'])?.pending == true)
        throw StateError('Projects are read-only during and after review.');
      transaction.update(ref, {
        if (title != null) 'projectName': title,
        if (description != null) 'projectDescription': description.trim(),
        if (isUrgent != null) 'isUrgent': isUrgent,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> saveProjectEdits({
    required ProjectModel original,
    required String name,
    required String description,
    required bool isUrgent,
    DateTime? deadlineAt,
    bool clearDeadline = false,
    required List<TaskModel> originalTasks,
    required List<TaskModel> tasks,
    required bool updateCompletion,
  }) async {
    final projectId = original.id;
    final title = name.trim();
    if (projectId == null || title.isEmpty) {
      throw ArgumentError('A project and name are required.');
    }
    final projectRef = _firestore.collection('projects').doc(projectId);
    final taskRefs = projectRef.collection('tasks');
    final inserted = <DocumentReference<Map<String, dynamic>>, TaskModel>{};
    final updated = <String, Map<String, dynamic>>{};
    final existing = {for (final task in originalTasks) task.id!: task};
    final removed = existing.keys.toSet();
    for (final task in tasks) {
      final id = task.id;
      if (id == null) {
        inserted[taskRefs.doc()] = task;
      } else {
        final before = existing[id];
        if (before == null || !removed.remove(id)) {
          throw ArgumentError('The task does not belong to this edit.');
        }
        final changes = _taskPlanChanges(before, task);
        if (changes.isNotEmpty) updated[id] = changes;
      }
    }

    final projectChanges = <String, dynamic>{
      if (title != original.projectName) 'projectName': title,
      if (description.trim() != original.projectDescription)
        'projectDescription': description.trim(),
      if (isUrgent != original.isUrgent) 'isUrgent': isUrgent,
      if (clearDeadline && original.deadlineAt != null)
        'deadlineAt': FieldValue.delete()
      else if (deadlineAt != null &&
          original.deadlineAt?.isAtSameMomentAs(deadlineAt) != true)
        'deadlineAt': deadlineAt,
    };
    final taskEdits =
        inserted.isNotEmpty || updated.isNotEmpty || removed.isNotEmpty;
    if (projectChanges.isEmpty && !taskEdits) return;
    final refreshCompletion =
        updateCompletion && (inserted.isNotEmpty || removed.isNotEmpty);

    await _firestore.runTransaction((transaction) async {
      final current = await readProjectForWrite(transaction, projectRef);
      if (current == null) throw StateError('This project no longer exists.');
      if (current.stage == ProjectStage.finished ||
          ReviewState.read(current.project['reviewStatus'])?.pending == true)
        throw StateError('Projects are read-only during and after review.');
      if (current.project['departmentId'] != original.departmentId) {
        throw StateError(
          'The project department changed. Reopen the project to edit it.',
        );
      }
      final effectiveDeadline = projectChanges.containsKey('deadlineAt')
          ? dateValue(projectChanges['deadlineAt'])
          : dateValue(current.project['deadlineAt']);
      if (projectChanges.containsKey('deadlineAt')) {
        _validateNewDeadline(effectiveDeadline);
      }
      final remaining = [
        for (final entry in current.tasks.entries)
          if (!removed.contains(entry.key))
            TaskModel.fromJson({...entry.value, ...?updated[entry.key]}),
        ...inserted.values,
      ];
      validateTaskDeadlines(remaining, effectiveDeadline);

      final writes = <void Function()>[];
      final timers = TaskTimeService(_firestore);
      for (final id in {...updated.keys, ...removed}) {
        final ref = taskRefs.doc(id);
        final fields = current.tasks[id];
        if (fields == null) {
          if (removed.contains(id)) continue;
          throw StateError(
            'A task was removed. Reopen the project to edit it.',
          );
        }
        final changing = updated[id];
        final review = ReviewState.read(fields['reviewStatus']);
        if (review?.pending == true || review == ReviewState.approved) {
          throw StateError('Submitted and approved tasks are read-only.');
        }
        if (changing == null && taskHasStarted(TaskModel.fromJson(fields))) {
          throw StateError('Tasks that have started can’t be removed.');
        }
        final reassigning =
            changing != null &&
            changing.containsKey('assignedUserId') &&
            changing['assignedUserId'] != fields['assignedUserId'];
        final stop = await timers.prepareStop(
          transaction,
          ref,
          reassigning ? fields : null,
          clearTask: false,
        );
        writes.add(() {
          stop();
          if (changing == null) {
            transaction.delete(ref);
          } else {
            transaction.update(ref, {
              ...changing,
              if (reassigning) 'activeSessionId': null,
              if (reassigning) 'activeTimerUserId': null,
              'lastUpdated': FieldValue.serverTimestamp(),
            });
          }
        });
      }

      for (final write in writes) {
        write();
      }
      for (final entry in inserted.entries) {
        transaction.set(entry.key, {
          ...entry.value.toJson(),
          if (original.departmentId != null)
            'departmentId': original.departmentId,
        });
      }
      final refreshLegacyCompletion =
          refreshCompletion &&
          current.project['reviewRequired'] != true &&
          current.project['reviewStatus'] == null &&
          remaining.every((task) => task.review == null);
      transaction.update(projectRef, {
        ...projectChanges,
        if (refreshLegacyCompletion)
          'isCompleted':
              remaining.isNotEmpty &&
              remaining.every((task) => task.status == 'Completed'),
        if (refreshLegacyCompletion)
          'completedDate': calculateProjectCompletionDate(remaining),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Map<String, dynamic> _taskPlanChanges(TaskModel before, TaskModel edited) => {
    if (before.title != edited.title) 'title': edited.title,
    if (!before.startDate.isAtSameMomentAs(edited.startDate) ||
        !before.endDate.isAtSameMomentAs(edited.endDate)) ...{
      'startDate': edited.startDate,
      'endDate': edited.endDate,
    },
    if (before.assignedUserId != edited.assignedUserId)
      'assignedUserId': edited.assignedUserId,
    if (before.assignedUserId != edited.assignedUserId ||
        before.assignedUserName != edited.assignedUserName)
      'assignedUserName': edited.assignedUserName,
    if (before.assignedUserId != edited.assignedUserId)
      'assignedUserImage': null,
  };

  void _validateNewDeadline(DateTime? deadline) {
    if (deadline != null &&
        !WorkSchedule.isValidDeadline(deadline, clock.now())) {
      throw StateError('Choose a future deadline during office hours.');
    }
  }

  // Delete a project and its tasks (subcollection)
  Future<void> deleteProjectWithTasks(String projectId) async {
    final projectRef = _firestore.collection('projects').doc(projectId);
    var finished = false;
    while (!finished) {
      finished = await _firestore.runTransaction((transaction) async {
        final current = await readProjectForWrite(transaction, projectRef);
        if (current == null) return true;
        if (current.stage != ProjectStage.notStarted) {
          throw StateError(
            'Only projects that have not started can be deleted.',
          );
        }
        // Leave the project in place until every task has been removed, even
        // for older projects that exceed the limit of a single transaction.
        const limit = 499;
        for (final id in current.tasks.keys.take(limit)) {
          transaction.delete(projectRef.collection('tasks').doc(id));
        }
        final lastBatch = current.tasks.length <= limit;
        if (lastBatch) transaction.delete(projectRef);
        return lastBatch;
      });
    }
  }

  // Helper: Map snapshot to list of ProjectModel
  List<ProjectModel> _mapDocsToProjects(List<QueryDocumentSnapshot> docs) {
    return docs.map((doc) {
      return ProjectModel.fromJson({
        ...doc.data() as Map<String, dynamic>,
        'id': doc.id,
      });
    }).toList();
  }

  List<ProjectModel> _mapSnapshotToProjects(QuerySnapshot snapshot) {
    return _mapDocsToProjects(snapshot.docs);
  }
}
