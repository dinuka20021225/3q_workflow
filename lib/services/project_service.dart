import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/widgets/helper_function.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/project_model.dart';

class ProjectService {
  final FirebaseFirestore _firestore;

  ProjectService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  // In your ProjectService or wherever you create projects
  Future<String> createProject(
    ProjectModel project,
    UserModel currentUser,
  ) async {
    try {
      final projectWithCreator = ProjectModel(
        projectName: project.projectName,
        projectDescription: project.projectDescription,
        createdById: currentUser.id,
        createdByName: currentUser.name, // Make sure to use the user's name
      );

      final docRef = await _firestore
          .collection('projects')
          .add(projectWithCreator.toJson());
      return docRef.id;
    } catch (e) {
      throw Exception('Failed to create project: $e');
    }
  }

  /// Commit the project and its initial tasks together, so retries cannot leave
  /// an empty project behind after a partial upload failure.
  Future<String> createProjectWithTasks(
    ProjectModel project,
    UserModel user,
    List<TaskModel> tasks,
  ) async {
    if (tasks.isEmpty) throw ArgumentError('Add at least one task.');
    if (tasks.length > 499)
      throw ArgumentError('A project can start with at most 499 tasks.');
    final ref = _firestore.collection('projects').doc();
    final batch = _firestore.batch();
    final completed = tasks.every((task) => task.status == 'Completed');
    batch.set(
      ref,
      project
          .copyWith(
            createdById: user.id,
            createdByName: user.name,
            isCompleted: completed,
            completedDate: completed
                ? calculateProjectCompletionDate(tasks)
                : null,
          )
          .toJson(),
    );
    for (final task in tasks) {
      batch.set(ref.collection('tasks').doc(), task.toJson());
    }
    await batch.commit();
    return ref.id;
  }

  // Update existing project
  Future<void> updateProject(String projectId, ProjectModel project) async {
    try {
      await _firestore
          .collection('projects')
          .doc(projectId)
          .update(project.toJson());
    } catch (e) {
      throw Exception('Failed to update project: $e');
    }
  }

  // Listen to all projects
  Stream<List<ProjectModel>> getProjectsStream() {
    return _firestore
        .collection('projects')
        .snapshots()
        .map(_mapSnapshotToProjects);
  }

  // Get ongoing projects only
  Stream<List<ProjectModel>> getOngoingProjectsStream() {
    return _firestore
        .collection('projects')
        .where('isCompleted', isEqualTo: false)
        .snapshots()
        .map(_mapSnapshotToProjects);
  }

  // Get completed projects only
  Stream<List<ProjectModel>> getCompletedProjectsStream() {
    return _firestore
        .collection('projects')
        .where('isCompleted', isEqualTo: true)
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

  // Get all projects (non-stream)
  Future<List<ProjectModel>> getAllProjects() async {
    try {
      final querySnapshot = await _firestore.collection('projects').get();
      return _mapDocsToProjects(querySnapshot.docs);
    } catch (e) {
      throw Exception('Failed to get all projects: $e');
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
      final batch = _firestore.batch();
      for (final task in tasks.docs) {
        batch.delete(task.reference);
      }
      await batch.commit();
    }
    await projectRef.delete();
  }

  // Mark project as completed
  Future<void> markProjectAsCompleted(String projectId) async {
    try {
      await _firestore.collection('projects').doc(projectId).update({
        'isCompleted': true,
        'updatedAt': DateTime.now(),
      });
    } catch (e) {
      throw Exception('Failed to mark project as completed: $e');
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

  Future<void> updateProjectCompletion(
    String projectId,
    List<TaskModel> tasks,
  ) async {
    final allCompleted =
        tasks.isNotEmpty && tasks.every((task) => task.status == 'Completed');
    final completionDate = allCompleted
        ? calculateProjectCompletionDate(tasks)
        : null;

    await _firestore.collection('projects').doc(projectId).update({
      'isCompleted': allCompleted,
      'completedDate': completionDate,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Add these methods to your ProjectService class
  Stream<List<ProjectModel>> getProjectsWithUserTasks(String userId) {
    return _firestore.collection('projects').snapshots().asyncMap((
      snapshot,
    ) async {
      final projects = _mapDocsToProjects(snapshot.docs);
      final List<Future<bool>> projectChecks = [];

      for (final project in projects) {
        projectChecks.add(_doesProjectHaveUserTasks(project.id!, userId));
      }

      final results = await Future.wait(projectChecks);
      final filteredProjects = <ProjectModel>[];

      for (int i = 0; i < projects.length; i++) {
        if (results[i]) {
          filteredProjects.add(projects[i]);
        }
      }

      return filteredProjects;
    });
  }

  Stream<List<ProjectModel>> getOngoingProjectsWithUserTasks(String userId) {
    return _firestore
        .collection('projects')
        .where('isCompleted', isEqualTo: false)
        .snapshots()
        .asyncMap((snapshot) async {
          final projects = _mapDocsToProjects(snapshot.docs);
          final List<Future<bool>> projectChecks = [];

          for (final project in projects) {
            projectChecks.add(_doesProjectHaveUserTasks(project.id!, userId));
          }

          final results = await Future.wait(projectChecks);
          final filteredProjects = <ProjectModel>[];

          for (int i = 0; i < projects.length; i++) {
            if (results[i]) {
              filteredProjects.add(projects[i]);
            }
          }

          return filteredProjects;
        });
  }

  Future<bool> _doesProjectHaveUserTasks(
    String projectId,
    String userId,
  ) async {
    try {
      final querySnapshot = await _firestore
          .collection('projects')
          .doc(projectId)
          .collection('tasks')
          .where('assignedUserId', isEqualTo: userId)
          .limit(1) // We only need to know if at least one exists
          .get();

      return querySnapshot.docs.isNotEmpty;
    } catch (e) {
      print('Error checking user tasks in project $projectId: $e');
      return false;
    }
  }

  // Get finished projects that have tasks assigned to a specific user
  Stream<List<ProjectModel>> getFinishedProjectsWithUserTasks(String userId) {
    return _firestore
        .collection('projects')
        .where('isCompleted', isEqualTo: true)
        .snapshots()
        .asyncMap((snapshot) async {
          final projects = _mapDocsToProjects(snapshot.docs);
          final List<Future<bool>> projectChecks = [];

          for (final project in projects) {
            projectChecks.add(_doesProjectHaveUserTasks(project.id!, userId));
          }

          final results = await Future.wait(projectChecks);
          final filteredProjects = <ProjectModel>[];

          for (int i = 0; i < projects.length; i++) {
            if (results[i]) {
              filteredProjects.add(projects[i]);
            }
          }

          return filteredProjects;
        });
  }
}
