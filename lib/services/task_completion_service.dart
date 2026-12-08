import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/task_completion.dart';

class TaskCompletionService {
  const TaskCompletionService(this.db);

  final FirebaseFirestore db;

  Stream<List<TaskCompletion>> watch({
    String? departmentId,
    String? employeeId,
  }) {
    Query<Map<String, dynamic>> query = db.collection('taskCompletions');
    if (departmentId != null)
      query = query.where('departmentId', isEqualTo: departmentId);
    if (employeeId != null)
      query = query.where('employeeId', isEqualTo: employeeId);
    return query.snapshots().map(
      (snapshot) => snapshot.docs
          .map((doc) => TaskCompletion.fromMap(doc.data()))
          .toList(),
    );
  }

  String? record(
    Transaction transaction,
    DocumentReference<Map<String, dynamic>> task,
    Map<String, dynamic> data,
  ) {
    final departmentId = data['departmentId'];
    if (departmentId is! String) return null;
    final record = db.collection('taskCompletions').doc();
    transaction.set(record, {
      'departmentId': departmentId,
      'employeeId': data['assignedUserId'],
      'projectId': task.parent.parent!.id,
      'taskId': task.id,
      'title': data['title'] as String? ?? '',
      'completedAt': FieldValue.serverTimestamp(),
    });
    return record.id;
  }
}
