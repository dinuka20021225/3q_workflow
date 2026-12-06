import 'dart:async';

import 'package:_3q_workflow/models/daily_task_activity.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/task_time_entry.dart';
import 'package:_3q_workflow/models/work_schedule.dart';
import 'package:_3q_workflow/pages/navigation_pages/daily_work_page.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/services/user_service.dart';
import 'package:_3q_workflow/services/workspace_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

DateTime at(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, day, hour, minute).subtract(WorkSchedule.offset);
ProjectModel project() => ProjectModel(
  id: 'p',
  projectName: 'Assembly',
  projectDescription: '',
  createdById: 'owner',
  createdByName: 'Owner',
  departmentId: 'd',
);
TaskModel task({
  String status = 'Not Started',
  String employee = 'member',
  DateTime? completed,
}) => TaskModel(
  id: 't',
  title: 'Prepare artwork',
  startDate: at(7, 8),
  endDate: at(8, 17),
  status: status,
  assignedUserId: employee,
  actualEndDate: completed,
);
TaskTimeEntry entry({
  String id = 's',
  String user = 'member',
  String taskId = 't',
  DateTime? start,
  DateTime? end,
}) => TaskTimeEntry(
  id: id,
  projectId: 'p',
  taskId: taskId,
  employeeId: user,
  departmentId: 'd',
  startedAt: start ?? at(7, 8),
  endedAt: end,
);

class _User extends Fake implements User {
  _User(this.uid);
  @override
  final String uid;
  @override
  String get email => '$uid@example.test';
  @override
  bool get emailVerified => false;
}

class _Tasks extends TaskService {
  _Tasks(this.db) : super(firestore: db);
  final FirebaseFirestore db;
  final updates = StreamController<Map<String, List<TaskModel>>>.broadcast();
  Future<void> refresh() async => updates.add({'p': await getTasksOnce('p')});
  Stream<Map<String, List<TaskModel>>> watch() async* {
    yield {'p': await getTasksOnce('p')};
    yield* updates.stream;
  }

  @override
  Stream<Map<String, List<TaskModel>>> getTasksByProjectStream() => watch();
  @override
  Stream<Map<String, List<TaskModel>>> getTasksByProjectStreamForDepartment(
    String id,
  ) => watch();
}

void main() {
  List<DailyTaskActivity> activities({
    List<TaskTimeEntry> entries = const [],
    TaskModel? current,
    int day = 7,
    bool available = false,
  }) => dailyTaskActivities(
    projects: [project()],
    tasksFor: (_) => [current ?? task()],
    entries: entries,
    userId: 'member',
    departmentId: 'd',
    day: DateTime.utc(2026, 12, day),
    now: at(8, 17),
    includeAvailable: available,
  );

  test(
    'Assigned tasks are available, not reported as work before starting',
    () {
      expect(activities(), isEmpty);
      final items = activities(available: true);
      expect(items.single.hasActivity, false);
      expect(
        items.single.time(DateTime.utc(2026, 12, 7), at(8, 17)),
        Duration.zero,
      );
      expect(
        activities(current: task(employee: 'other'), available: true),
        isEmpty,
      );
    },
  );
  test('Repeated sessions form one task row and exclude breaks', () {
    final items = activities(
      entries: [
        entry(end: at(7, 10)),
        entry(id: 's2', start: at(7, 10), end: at(7, 12)),
      ],
    );
    expect(items.length, 1);
    expect(
      items.single.time(DateTime.utc(2026, 12, 7), at(8, 17)),
      const Duration(hours: 3, minutes: 45),
    );
  });
  test('Overnight activity splits time by business day and completion appears only on completion day', () {
    final record = entry(start: at(7, 16), end: at(8, 9));
    final completed = task(status: 'Completed', completed: at(8, 9));
    final monday = activities(entries: [record], current: completed).single;
    final tuesday = activities(
      entries: [record],
      current: completed,
      day: 8,
    ).single;
    expect(monday.completedToday, false);
    expect(tuesday.completedToday, true);
    expect(
      monday.time(DateTime.utc(2026, 12, 7), at(8, 17)),
      const Duration(hours: 1),
    );
    expect(
      tuesday.time(DateTime.utc(2026, 12, 8), at(8, 17)),
      const Duration(hours: 1),
    );
  });
  test('After hours completion still appears with zero working time', () {
    final result = activities(
      day: 5,
      entries: [entry(start: at(5, 22), end: at(5, 23))],
      current: task(status: 'Completed', completed: at(5, 23)),
    ).single;
    expect(result.completedToday, true);
    expect(result.time(DateTime.utc(2026, 12, 5), at(8, 17)), Duration.zero);
  });
  test(
    'Other employees and adjacent days cannot leak into personal activity',
    () {
      expect(
        activities(
          entries: [entry(user: 'other', end: at(7, 9))],
        ),
        isEmpty,
      );
      expect(
        activities(
          entries: [entry(start: at(6, 23), end: at(7, 0))],
        ),
        isEmpty,
      );
      expect(
        activities(
          entries: [entry(start: at(8, 0), end: at(8, 9))],
        ),
        isEmpty,
      );
    },
  );
  test(
    'Removed tasks retain recorded time and are not fabricated as complete',
    () {
      final items = dailyTaskActivities(
        projects: [],
        tasksFor: (_) => [],
        entries: [entry(end: at(7, 9))],
        userId: 'member',
        day: DateTime.utc(2026, 12, 7),
        now: at(8, 17),
      );
      expect(items.single.task, isNull);
      expect(items.single.completedToday, false);
      expect(
        items.single.time(DateTime.utc(2026, 12, 7), at(8, 17)),
        const Duration(hours: 1),
      );
    },
  );

  testWidgets(
    'Owner drills into live department activity without submitted reports',
    (tester) async {
      final db = FakeFirebaseFirestore();
      final auth = StreamController<User?>();
      final tasks = _Tasks(db);
      final workspace = WorkspaceService(firestore: db);
      await db.collection('workspace').doc('ownership').set({
        'ownerUid': 'owner',
      });
      await workspace.departments.doc('d').set({
        'name': 'Assembly',
        'headUid': 'head',
      });
      await workspace.departments.doc('other').set({
        'name': 'Sales',
        'headUid': null,
      });
      for (final uid in ['owner', 'head', 'member', 'other']) {
        await db.collection('users').doc(uid).set({
          'name': uid,
          'email': '$uid@example.test',
          'departmentId': uid == 'owner'
              ? null
              : uid == 'other'
              ? 'other'
              : 'd',
        });
      }
      await db.collection('projects').doc('p').set(project().toJson());
      final now = DateTime.now();
      await db.collection('projects').doc('p').collection('tasks').doc('t').set(
        {
          ...task(status: 'Completed', completed: now).toJson(),
          'departmentId': 'd',
        },
      );
      await db.collection('taskTimeEntries').doc('s').set({
        'projectId': 'p',
        'taskId': 't',
        'employeeId': 'member',
        'departmentId': 'd',
        'startedAt': now.subtract(const Duration(minutes: 1)),
        'endedAt': now,
      });
      final session = HomeDataProvider(
        authChanges: auth.stream,
        workspace: workspace,
        projects: ProjectService(firestore: db),
        tasks: tasks,
        users: UserService(firestore: db),
      );
      addTearDown(() async {
        session.dispose();
        await auth.close();
        await tasks.updates.close();
      });
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: session,
          child: const MaterialApp(home: DailyWorkPage()),
        ),
      );
      auth.add(_User('owner'));
      await tester.pumpAndSettle();
      expect(find.text('1/2 employees with activity'), findsOneWidget);
      expect(find.text('1 tasks completed'), findsOneWidget);
      expect(find.text('Sales'), findsOneWidget);
      await tester.tap(find.text('Assembly'));
      await tester.pumpAndSettle();
      expect(find.text('Head & team members'), findsOneWidget);
      expect(find.text('head'), findsOneWidget);
      expect(find.text('member'), findsOneWidget);
      expect(find.text('other'), findsNothing);
      expect(find.text('No task activity on this day'), findsOneWidget);
      await tester.ensureVisible(find.text('member'));
      await tester.tap(find.text('member'));
      await tester.pumpAndSettle();
      expect(find.text('Prepare artwork'), findsOneWidget);
      expect(find.text('Completed today'), findsOneWidget);
      expect(find.text('Complete'), findsNothing);
      expect(find.text('Submit Day'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final uid in ['member', 'head']) {
    testWidgets(
      '$uid starts, pauses, resumes and completes from Today without a checklist',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final db = FakeFirebaseFirestore();
        final workspace = WorkspaceService(firestore: db);
        await workspace.departments.doc('d').set({
          'name': 'Assembly',
          'headUid': 'head',
        });
        await workspace.members.doc(uid).set({'departmentId': 'd'});
        await db.collection('users').doc(uid).set({
          'name': uid,
          'departmentId': 'd',
          'email': '$uid@example.test',
        });
        await db.collection('projects').doc('p').set(project().toJson());
        final ref = db
            .collection('projects')
            .doc('p')
            .collection('tasks')
            .doc('t');
        await ref.set({...task(employee: uid).toJson(), 'departmentId': 'd'});
        final auth = StreamController<User?>();
        final tasks = _Tasks(db);
        final session = HomeDataProvider(
          authChanges: auth.stream,
          workspace: workspace,
          projects: ProjectService(firestore: db),
          tasks: tasks,
          users: UserService(firestore: db),
        );
        addTearDown(() async {
          session.dispose();
          await auth.close();
          await tasks.updates.close();
        });
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: session,
            child: const MaterialApp(home: DailyWorkPage()),
          ),
        );
        auth.add(_User(uid));
        await tester.pumpAndSettle();
        expect(find.text('Add work'), findsNothing);
        expect(find.text('Submit Day'), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        await tester.scrollUntilVisible(find.text('Prepare artwork'), 120);
        expect(find.text('Prepare artwork'), findsOneWidget);
        Future<void> press(String label) async {
          await tester.scrollUntilVisible(
            find.text(label),
            label == 'Start' ? 100 : -100,
          );
          await tester.ensureVisible(find.text(label));
          await tester.pumpAndSettle();
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
          await tasks.refresh();
          await tester.pumpAndSettle();
        }

        await press('Start');
        expect((await ref.get()).data()!['activeSessionId'], isNotNull);
        await press('Pause');
        expect((await ref.get()).data()!['activeSessionId'], isNull);
        await press('Resume');
        expect((await ref.get()).data()!['activeSessionId'], isNotNull);
        await press('Complete');
        expect((await ref.get()).data()!['status'], 'Completed');
        expect(
          (await db.collection('taskTimers').doc(uid).get()).exists,
          false,
        );
        expect(find.text('Completed today'), findsOneWidget);
        expect(find.byType(Checkbox), findsNothing);
        expect((await db.collection('dailyWork').get()).docs, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
