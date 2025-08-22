import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/task_model.dart';

class TaskService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<String> createTask(String projectId, TaskModel task) async {
    try {
      final docRef = await _firestore
          .collection('projects')
          .doc(projectId)
          .collection('tasks')
          .add(task.toJson());
      return docRef.id;
    } catch (e) {
      throw Exception('Failed to create task: $e');
    }
  }

  Stream<List<TaskModel>> getTasksForProject(String projectId) {
    return _firestore
        .collection('projects')
        .doc(projectId)
        .collection('tasks')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return TaskModel.fromJson({...doc.data(), 'id': doc.id});
      }).toList();
    });
  }

  Future<void> updateTask(
      String projectId, String taskId, TaskModel task) async {
    try {
      await _firestore
          .collection('projects')
          .doc(projectId)
          .collection('tasks')
          .doc(taskId)
          .update(task.toJson());
    } catch (e) {
      throw Exception('Failed to update task: $e');
    }
  }

  Future<void> deleteTask(String projectId, String taskId) async {
    try {
      await _firestore
          .collection('projects')
          .doc(projectId)
          .collection('tasks')
          .doc(taskId)
          .delete();
    } catch (e) {
      throw Exception('Failed to delete task: $e');
    }
  }

  Future<List<TaskModel>> getAllTasks() async {
    try {
      final querySnapshot = await _firestore.collectionGroup('tasks').get();
      return querySnapshot.docs.map((doc) {
        return TaskModel.fromJson({...doc.data(), 'id': doc.id});
      }).toList();
    } catch (e) {
      throw Exception('Failed to get all tasks: $e');
    }
  }

  Future<void> updateTaskStatus({
    required String projectId,
    required String taskId,
    required String status,
  }) async {
    try {
      final data = <String, dynamic>{
        'status': status,
        'lastUpdated':
            FieldValue.serverTimestamp(), // Add last updated timestamp
      };

      if (status == 'Completed') {
        data['actualEndDate'] = FieldValue
            .serverTimestamp(); // Use server timestamp for consistency
      }

      await FirebaseFirestore.instance
          .collection('projects')
          .doc(projectId)
          .collection('tasks')
          .doc(taskId)
          .update(data);
    } catch (e) {
      // Log the error or rethrow with more context
      print('Error updating task status: $e');
      throw Exception('Failed to update task status: $e');
    }
  }

  Future<List<TaskModel>> getTasksOnce(String projectId) async {
    try {
      final querySnapshot = await _firestore
          .collection('projects')
          .doc(projectId)
          .collection('tasks')
          .get();

      return querySnapshot.docs.map((doc) {
        return TaskModel.fromJson({...doc.data(), 'id': doc.id});
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch tasks once: $e');
    }
  }

  Future<void> completeTask(String projectId, String taskId) async {
    await FirebaseFirestore.instance
        .collection('projects')
        .doc(projectId)
        .collection('tasks')
        .doc(taskId)
        .update({
      'status': 'Completed',
      'actualEndDate': Timestamp.fromDate(DateTime.now()),
    });
  }

  Future<List<TaskModel>> getTasksAssignedToUserInProject(
      String projectId, String userId) async {
    try {
      final querySnapshot = await _firestore
          .collection('projects')
          .doc(projectId)
          .collection('tasks')
          .where('assignedUserId', isEqualTo: userId)
          .get();

      return querySnapshot.docs.map((doc) {
        return TaskModel.fromJson({...doc.data(), 'id': doc.id});
      }).toList();
    } catch (e) {
      throw Exception('Failed to get user tasks in project: $e');
    }
  }

  Stream<List<TaskModel>> getTasksStream() {
    return _firestore
        .collectionGroup('tasks')
        .snapshots()
        .map(_mapSnapshotToTasks);
  }

  List<TaskModel> _mapSnapshotToTasks(QuerySnapshot snapshot) {
    return snapshot.docs.map((doc) {
      return TaskModel.fromJson(
          {...doc.data() as Map<String, dynamic>, 'id': doc.id});
    }).toList();
  }
}
