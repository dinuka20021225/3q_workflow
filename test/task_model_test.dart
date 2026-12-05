import 'package:_3q_workflow/models/task_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

// Test double: no Firestore platform connection is needed for model parsing.
// ignore: subtype_of_sealed_class
class _TaskDocument implements QueryDocumentSnapshot<Map<String, dynamic>> {
  @override
  String get id => 'task-document-id';

  @override
  Map<String, dynamic> data() => {
    'id': 'stale-id',
    'title': 'Review project',
    'startDate': Timestamp.fromDate(DateTime(2026, 12, 5)),
    'endDate': Timestamp.fromDate(DateTime(2026, 12, 6)),
    'status': 'Completed',
    'actualEndDate': Timestamp.fromDate(DateTime(2026, 12, 6)),
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('Firestore task keeps document ID and converts timestamps', () {
    final task = TaskModel.fromFirestore(_TaskDocument());

    expect(task.id, 'task-document-id');
    expect(task.title, 'Review project');
    expect(task.startDate, DateTime(2026, 12, 5));
    expect(task.endDate, DateTime(2026, 12, 6));
    expect(task.actualEndDate, DateTime(2026, 12, 6));
    expect(task.status, 'Completed');
  });
}
