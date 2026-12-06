import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/services/user_service.dart';
import 'package:_3q_workflow/routers/router.dart';
import 'package:clock/clock.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:_3q_workflow/models/work_schedule.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/project_stage.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/task_time_entry.dart';
import 'package:_3q_workflow/services/task_time_service.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/services/workspace_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

DateTime at(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, day, hour, minute).subtract(WorkSchedule.offset);
TaskModel model(String status, {bool started = false}) => TaskModel(
  title: 'Task',
  startDate: DateTime(2026),
  endDate: DateTime(2026),
  status: status,
  timeTrackingStarted: started,
);
ProjectModel project({DateTime? startedAt}) => ProjectModel(
  projectName: 'Project',
  projectDescription: '',
  createdById: 'head',
  createdByName: 'Head',
  startedAt: startedAt,
);

class _Employee extends Fake implements User {
  @override
  String get uid => 'employee';
  @override
  String get email => 'employee@example.com';
}

class _StageTasks extends TaskService {
  _StageTasks(FirebaseFirestore db) : super(firestore: db);
  final updates = StreamController<Map<String, List<TaskModel>>>.broadcast();
  @override
  Stream<Map<String, List<TaskModel>>> getTasksByProjectStream() async* {
    yield {
      'p': [model('Not Started')],
    };
    yield* updates.stream;
  }
}

void main() {
  testWidgets('Projects move automatically through all three list sections', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    await db.collection('projects').doc('p').set(project().toJson());
    await db.collection('users').doc('employee').set({'name': 'Employee'});
    final auth = StreamController<User?>();
    final tasks = _StageTasks(db);
    final session = HomeDataProvider(
      authChanges: auth.stream,
      projects: ProjectService(firestore: db),
      tasks: tasks,
      users: UserService(firestore: db),
    );
    final router = createAppRouter(session, initialLocation: '/not-started');
    addTearDown(() async {
      router.dispose();
      session.dispose();
      await auth.close();
      await tasks.updates.close();
    });
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: session,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    auth.add(_Employee());
    await tester.pumpAndSettle();
    expect(find.text('Not Started Projects'), findsOneWidget);
    expect(find.text('Project'), findsOneWidget);
    tasks.updates.add({
      'p': [model('Ongoing', started: true)],
    });
    await tester.pumpAndSettle();
    expect(find.text('Project'), findsNothing);
    await tester.tap(find.text('Ongoing'));
    await tester.pumpAndSettle();
    expect(find.text('Project'), findsOneWidget);
    tasks.updates.add({
      'p': [model('Completed', started: true)],
    });
    await tester.pumpAndSettle();
    expect(find.text('Project'), findsNothing);
    await tester.tap(find.text('Finished'));
    await tester.pumpAndSettle();
    expect(find.text('Project'), findsOneWidget);
    tasks.updates.add({
      'p': [model('Ongoing', started: true)],
    });
    await tester.pumpAndSettle();
    expect(find.text('Project'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('Weekday capacity excludes all three breaks', () {
    expect(
      WorkSchedule.capacity(DateTime.utc(2026, 12, 7)),
      const Duration(hours: 7, minutes: 45),
    );
    expect(
      WorkSchedule.between(at(7, 0), at(7, 23)),
      const Duration(hours: 7, minutes: 45),
    );
  });
  test('Saturday counts morning tea and no lunch break; Sunday is off', () {
    expect(
      WorkSchedule.between(at(5, 8), at(5, 13)),
      const Duration(hours: 4, minutes: 45),
    );
    expect(
      WorkSchedule.between(at(5, 12, 30), at(5, 13)),
      const Duration(minutes: 30),
    );
    expect(WorkSchedule.between(at(6, 0), at(6, 23)), Duration.zero);
  });
  test('Every break and out-of-hours interval contributes zero', () {
    for (final (hour, minute, endHour, endMinute) in [
      (10, 0, 10, 15),
      (12, 30, 13, 15),
      (15, 0, 15, 15),
    ]) {
      expect(
        WorkSchedule.between(at(7, hour, minute), at(7, endHour, endMinute)),
        Duration.zero,
      );
    }
    expect(WorkSchedule.between(at(7, 17), at(8, 8)), Duration.zero);
    expect(
      WorkSchedule.between(at(7, 9, 55), at(7, 10, 20)),
      const Duration(minutes: 10),
    );
  });
  test('Overnight and weekend tasks sum only working windows', () {
    expect(
      WorkSchedule.between(at(7, 16), at(8, 10)),
      const Duration(hours: 3),
    );
    expect(
      WorkSchedule.between(at(4, 16), at(7, 9)),
      const Duration(hours: 6, minutes: 45),
    );
    expect(WorkSchedule.between(at(7, 10), at(7, 9)), Duration.zero);
  });
  test('Day totals split long sessions at Sri Lanka business dates', () {
    final entry = TaskTimeEntry(
      id: 'e',
      projectId: 'p',
      taskId: 't',
      employeeId: 'u',
      departmentId: 'd',
      startedAt: at(4, 16),
      endedAt: at(7, 9),
    );
    expect(
      entry.workingTime(day: DateTime.utc(2026, 12, 4), now: at(8, 12)),
      const Duration(hours: 1),
    );
    expect(
      entry.workingTime(day: DateTime.utc(2026, 12, 5), now: at(8, 12)),
      const Duration(hours: 4, minutes: 45),
    );
    expect(
      entry.workingTime(day: DateTime.utc(2026, 12, 6), now: at(8, 12)),
      Duration.zero,
    );
    expect(
      entry.workingTime(day: DateTime.utc(2026, 12, 7), now: at(8, 12)),
      const Duration(hours: 1),
    );
  });
  test(
    'Project stages distinguish new, started, finished and reopened work',
    () {
      expect(projectStage(project(), []), ProjectStage.notStarted);
      expect(
        projectStage(project(), [model('Not Started')]),
        ProjectStage.notStarted,
      );
      expect(
        projectStage(project(), [model('Ongoing'), model('Not Started')]),
        ProjectStage.ongoing,
      );
      expect(
        projectStage(project(), [model('Completed')]),
        ProjectStage.finished,
      );
      expect(
        projectStage(project(), [model('Ongoing', started: true)]),
        ProjectStage.ongoing,
      );
      expect(
        projectStage(project(startedAt: at(7, 9)), []),
        ProjectStage.ongoing,
      );
    },
  );

  group('Persistent server timer lifecycle', () {
    late DateTime now;
    late FakeFirebaseFirestore db;
    late TaskTimeService timers;
    late DocumentReference<Map<String, dynamic>> task;
    setUp(() async {
      await pumpEventQueue();
      now = at(7, 8);
      db = FakeFirebaseFirestore(clock: Clock(() => now));
      timers = TaskTimeService(db);
      await db.collection('projects').doc('p').set({
        'projectName': 'Project',
        'departmentId': 'd',
      });
      task = db.collection('projects').doc('p').collection('tasks').doc('t');
      await task.set({
        'title': 'Task',
        'assignedUserId': 'employee',
        'departmentId': 'd',
        'status': 'Not Started',
      });
    });
    test(
      'Start is idempotent and keeps one active timer across app instances',
      () async {
        await timers.start('p', 't', 'employee');
        await pumpEventQueue();
        now = at(7, 9);
        await TaskTimeService(db).start('p', 't', 'employee');
        await pumpEventQueue();
        expect((await db.collection('taskTimeEntries').get()).docs.length, 1);
        await pumpEventQueue();
        expect((await task.get()).data()!['status'], 'Ongoing');
        await pumpEventQueue();
        expect(
          (await task.get()).data()!['actualStartDate'],
          Timestamp.fromDate(at(7, 8)),
        );
        await pumpEventQueue();
        expect(
          (await db.collection('taskTimers').doc('employee').get()).exists,
          true,
        );
      },
    );
    test(
      'Pause and resume preserve history and exclude breaks and paused time',
      () async {
        await timers.start('p', 't', 'employee');
        await pumpEventQueue();
        now = at(7, 10, 30);
        await timers.pause('p', 't');
        await pumpEventQueue();
        now = at(7, 11);
        await timers.start('p', 't', 'employee');
        await pumpEventQueue();
        now = at(7, 13, 30);
        await timers.pause('p', 't');
        await pumpEventQueue();
        final entries = await timers.watch().first;
        await pumpEventQueue();
        expect(entries.length, 2);
        await pumpEventQueue();
        expect(
          entries.fold(
            Duration.zero,
            (total, item) => total + item.workingTime(now: now),
          ),
          const Duration(hours: 4),
        );
        await pumpEventQueue();
        expect(
          (await task.get()).data()!['actualStartDate'],
          Timestamp.fromDate(at(7, 8)),
        );
        await pumpEventQueue();
        expect(
          (await db.collection('taskTimers').doc('employee').get()).exists,
          false,
        );
      },
    );
    test(
      'Starting another task automatically pauses the old one atomically',
      () async {
        await timers.start('p', 't', 'employee');
        await task.parent.doc('next').set({
          'title': 'Next',
          'assignedUserId': 'employee',
          'departmentId': 'd',
          'status': 'Not Started',
        });
        await pumpEventQueue();
        now = at(7, 9);
        await timers.start('p', 'next', 'employee');
        await pumpEventQueue();
        expect((await task.get()).data()!['activeSessionId'], isNull);
        await pumpEventQueue();
        expect((await task.get()).data()!['status'], 'Ongoing');
        await pumpEventQueue();
        final entries = await timers.watch().first;
        await pumpEventQueue();
        expect(entries.where((entry) => entry.endedAt == null).length, 1);
        await pumpEventQueue();
        expect(
          (await db.collection('taskTimers').doc('employee').get())
              .data()!['taskId'],
          'next',
        );
      },
    );
    test(
      'Completion stops the timer without requiring employee project writes',
      () async {
        await timers.start('p', 't', 'employee');
        await pumpEventQueue();
        now = at(7, 17);
        await TaskService(firestore: db).updateTaskStatus(
          projectId: 'p',
          taskId: 't',
          status: 'Completed',
          updateProject: false,
        );
        await pumpEventQueue();
        expect((await task.get()).data()!['activeSessionId'], isNull);
        await pumpEventQueue();
        expect(
          (await db.collection('taskTimers').doc('employee').get()).exists,
          false,
        );
        await pumpEventQueue();
        expect(
          (await timers.watch().first).single.workingTime(now: now),
          const Duration(hours: 7, minutes: 45),
        );
        await pumpEventQueue();
        expect(
          projectStage(
            ProjectModel.fromJson((await task.parent.parent!.get()).data()!),
            [TaskModel.fromJson((await task.get()).data()!)],
          ),
          ProjectStage.finished,
        );
      },
    );
    test(
      'Metadata edits preserve a running timer; reassignment closes it',
      () async {
        await timers.start('p', 't', 'employee');
        final service = TaskService(firestore: db);
        await service.updateTask(
          'p',
          't',
          TaskModel(
            title: 'Renamed',
            startDate: now,
            endDate: now,
            status: 'Ongoing',
            assignedUserId: 'employee',
          ),
        );
        await pumpEventQueue();
        expect((await task.get()).data()!['activeSessionId'], isNotNull);
        await pumpEventQueue();
        now = at(7, 9);
        await service.updateTask(
          'p',
          't',
          TaskModel(
            title: 'Renamed',
            startDate: now,
            endDate: now,
            status: 'Ongoing',
            assignedUserId: 'other',
          ),
        );
        await pumpEventQueue();
        expect((await task.get()).data()!['activeSessionId'], isNull);
        await pumpEventQueue();
        expect(
          (await timers.watch().first).single.endedAt?.toUtc(),
          now.toUtc(),
        );
      },
    );
    test('Changing departments closes the old task session in the same transaction', () async {
      await db.collection('memberships').doc('employee').set({
        'departmentId': 'd',
      });
      await db.collection('users').doc('employee').set({
        'name': 'Employee',
        'departmentId': 'd',
      });
      await db.collection('departments').doc('d').set({'headUid': null});
      await timers.start('p', 't', 'employee');
      await pumpEventQueue();
      now = at(7, 9);
      await WorkspaceService(firestore: db)
          .changeEmployeeDepartment('employee', 'new');
      await pumpEventQueue();
      expect((await task.get()).data()!['activeSessionId'], isNull);
      await pumpEventQueue();
      expect(
        (await db.collection('taskTimers').doc('employee').get()).exists,
        false,
      );
    });
    test(
      'Editing a running task to completed closes its session and lock',
      () async {
        await timers.start('p', 't', 'employee');
        await pumpEventQueue();
        now = at(7, 9);
        await TaskService(firestore: db).updateTask(
          'p',
          't',
          TaskModel(
            title: 'Task',
            startDate: now,
            endDate: now,
            status: 'Completed',
            assignedUserId: 'employee',
          ),
        );
        await pumpEventQueue();
        expect((await task.get()).data()!['activeSessionId'], isNull);
        expect(
          (await db.collection('taskTimers').doc('employee').get()).exists,
          false,
        );
        final record = (await timers.watch().first).single;
        expect(record.endedAt?.toUtc(), now.toUtc());
        expect(record.workingTime(now: now), const Duration(hours: 1));
      },
    );
    test('Another employee cannot start the task', () async {
      await expectLater(
        timers.start('p', 't', 'someone-else'),
        throwsA(isA<StateError>()),
      );
      await pumpEventQueue();
      expect((await db.collection('taskTimeEntries').get()).docs, isEmpty);
    });
  });
}
