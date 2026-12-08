import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/project_stage.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/work_review.dart';
import 'package:_3q_workflow/services/work_review_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Direct task approval leaves the project open until its own final review',
    () async {
      final db = FakeFirebaseFirestore();
      await db.doc('workspace/ownership').set({'ownerUid': 'owner'});
      await db.doc('departments/design').set({'headUid': 'head'});
      final project = db.doc('projects/project');
      final task = project.collection('tasks').doc('task');
      await project.set({
        'departmentId': 'design',
        'createdById': 'head',
        'projectName': 'Design',
        'reviewRequired': true,
      });
      await task.set({
        'departmentId': 'design',
        'assignedUserId': 'member',
        'title': 'Artwork',
        'status': 'Ongoing',
      });
      final review = WorkReviewService(db);
      Future<void> apply(
        String actor,
        ReviewAction action, {
        bool isTask = false,
        String? comment,
      }) async {
        final current = (await (isTask ? task : project).get()).data()!;
        await review.apply(
          projectId: project.id,
          taskId: isTask ? task.id : null,
          actorId: actor,
          expectedEventId: current['reviewEventId'] as String?,
          action: action,
          comment: comment,
        );
      }

      Future<ProjectStage> stage() async => projectStage(
        ProjectModel.fromJson((await project.get()).data()!),
        [TaskModel.fromJson((await task.get()).data()!)],
      );

      await expectLater(apply('head', ReviewAction.submit), throwsStateError);
      await apply('member', ReviewAction.submit, isTask: true);
      await expectLater(
        apply('member', ReviewAction.approve, isTask: true),
        throwsStateError,
      );
      await apply('owner', ReviewAction.approve, isTask: true);
      expect(await stage(), ProjectStage.ongoing);
      final taskEvents = await review
          .history(project.id, taskId: task.id)
          .first;
      expect(taskEvents.first.type, ReviewEventType.ownerApprovedDirectly);
      expect(taskEvents.first.at, isNotNull);

      await apply('head', ReviewAction.submit);
      await expectLater(apply('head', ReviewAction.approve), throwsStateError);
      final firstSubmission =
          (await project.get()).data()!['reviewEventId'] as String;
      await apply(
        'owner',
        ReviewAction.requestChanges,
        comment: 'Update the handover details.',
      );
      expect(await stage(), ProjectStage.ongoing);
      await apply('head', ReviewAction.submit);
      await expectLater(
        review.apply(
          projectId: project.id,
          actorId: 'owner',
          expectedEventId: firstSubmission,
          action: ReviewAction.approve,
        ),
        throwsStateError,
      );
      await apply('owner', ReviewAction.approve);
      expect(await stage(), ProjectStage.finished);
      expect((await project.get()).data()!['completedDate'], isA<Timestamp>());
      final projectEvents = await review.history(project.id).first;
      expect(projectEvents, hasLength(4));
      expect(
        projectEvents
            .where((event) => event.type == ReviewEventType.changesRequested)
            .single
            .comment,
        'Update the handover details.',
      );
      expect(
        projectEvents
            .where((event) => event.type == ReviewEventType.ownerApproved)
            .single
            .at,
        isNotNull,
      );
    },
  );
}
