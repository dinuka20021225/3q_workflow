import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/project_model.dart';
import '../models/project_stage.dart';
import '../models/task_model.dart';

typedef ProjectWriteSnapshot = ({
  Map<String, dynamic> project,
  Map<String, Map<String, dynamic>> tasks,
  ProjectStage stage,
});

Future<ProjectWriteSnapshot?> readProjectForWrite(
  Transaction transaction,
  DocumentReference<Map<String, dynamic>> project,
) async {
  final data = (await transaction.get(project)).data();
  if (data == null) return null;

  // The query supplies IDs. Read those documents in the transaction so a task
  // starting or finishing during the operation invalidates the stage check.
  final listed = await project
      .collection('tasks')
      .get(const GetOptions(source: Source.server));
  final snapshots = await Future.wait(
    listed.docs.map((doc) => transaction.get(doc.reference)),
  );
  final tasks = <String, Map<String, dynamic>>{
    for (final doc in snapshots)
      if (doc.data() case final fields?) doc.id: fields,
  };
  return (
    project: data,
    tasks: tasks,
    stage: projectStage(ProjectModel.fromJson(data), [
      for (final task in tasks.values) TaskModel.fromJson(task),
    ]),
  );
}
