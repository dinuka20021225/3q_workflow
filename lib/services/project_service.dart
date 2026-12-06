import 'task_time_service.dart';

import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/widgets/helper_function.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/project_model.dart';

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
    final ref = _firestore.collection('projects').doc();
    final batch = _firestore.batch();
    final completed = tasks.every((task) => task.status == 'Completed');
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

  // Delete a project and its tasks (subcollection)
  Future<void> deleteProjectWithTasks(String projectId) async {
    final projectRef = _firestore.collection('projects').doc(projectId);
    // Firestore batches are limited to 500 writes. Keep the parent until every
    // task has been removed, allowing a failed deletion to be retried.
    while (true) {
      final tasks = await projectRef.collection('tasks').limit(400).get();
      if (tasks.docs.isEmpty) break;
      for (final task in tasks.docs) {
        if (task.data()['activeSessionId'] != null) {
          await TaskTimeService(_firestore).pause(projectId, task.id);
        }
      }
      final batch = _firestore.batch();
      for (final task in tasks.docs) {
        batch.delete(task.reference);
      }
      await batch.commit();
    }
    await projectRef.delete();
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
