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
import 'package:_3q_workflow/models/project_priority.dart';
import 'package:_3q_workflow/models/project_stage.dart';
import 'package:_3q_workflow/models/personal_project_work.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/task_time_entry.dart';
import 'package:_3q_workflow/services/task_time_service.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/services/workspace_service.dart';
import 'package:_3q_workflow/widgets/project_card.dart';
import 'package:_3q_workflow/widgets/project_deadline_clock.dart';
import 'package:_3q_workflow/widgets/project_deadline_field.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

DateTime at(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, day, hour, minute).subtract(WorkSchedule.offset);
TaskModel model(String status, {bool started = false}) => TaskModel(
  id: 't',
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
  test('Home orders personal ongoing work by deadline with urgent ties', () {
    ProjectModel active(String id, {bool urgent = false}) =>
        project(startedAt: at(4, 8)).copyWith(id: id, isUrgent: urgent);
    TaskModel assigned(
      String id,
      int day, {
      String user = 'employee',
      String status = 'Not Started',
      bool running = false,
    }) => TaskModel(
      id: id,
      title: id,
      startDate: at(1, 8),
      endDate: at(day, 8),
      assignedUserId: user,
      status: status,
      activeSessionId: running ? 'session' : null,
      activeTimerUserId: running ? user : null,
    );
    final projects = [
      active('upcoming', urgent: true),
      active('dueSoon'),
      active('today'),
      active('urgentToday', urgent: true),
      active('overdue'),
      active('running'),
      active('finished'),
      project().copyWith(id: 'notStarted'),
    ];
    final tasks = {
      'upcoming': [assigned('Tuesday', 8)],
      'dueSoon': [
        assigned('Monday', 7),
        assigned('Other employee', 2, user: 'other'),
      ],
      'today': [assigned('Normal today', 4)],
      'urgentToday': [assigned('Urgent today', 4)],
      'overdue': [assigned('Thursday', 3)],
      'running': [
        assigned('Current', 4, status: 'Ongoing', running: true),
        assigned('Completed', 2, status: 'Completed'),
      ],
      'finished': [assigned('Finished', 2, status: 'Completed')],
      'notStarted': [assigned('Not started', 2)],
    };
    final work = personalProjectWork(
      projects: projects,
      tasksFor: (id) => tasks[id] ?? [],
      userId: 'employee',
      now: at(4, 12),
    );
    expect(work.running?.task.title, 'Current');
    expect(work.running?.completed, 1);
    expect(work.running?.taskCount, 2);
    expect(work.counts, (overdue: 1, dueToday: 2, upcoming: 2));
    expect(work.projects.map((row) => row.task.title), [
      'Thursday',
      'Urgent today',
      'Normal today',
      'Monday',
      'Tuesday',
    ]);
    expect(work.projects[3].priority, PersonalWorkPriority.dueSoon);
    expect(work.projects[4].priority, PersonalWorkPriority.upcoming);
  });

  test(
    'Deadline options include office close and skip breaks and past times',
    () {
      final monday = DateTime(2026, 12, 7);
      final saturday = DateTime(2026, 12, 12);
      final sunday = DateTime(2026, 12, 13);
      final mondayOptions = WorkSchedule.deadlineMinutes(monday, at(7, 7));
      expect(mondayOptions.first, 8 * 60);
      expect(mondayOptions.last, 17 * 60);
      expect(
        mondayOptions,
        containsAll([10 * 60 + 15, 13 * 60 + 5, 15 * 60 + 10]),
      );
      for (final breakStart in [10 * 60, 12 * 60 + 30, 15 * 60]) {
        expect(mondayOptions, isNot(contains(breakStart)));
        expect(
          WorkSchedule.isValidDeadline(
            WorkSchedule.atMinute(monday, breakStart),
            at(7, 7),
          ),
          isFalse,
        );
      }
      expect(
        WorkSchedule.deadlineMinutes(monday, at(7, 12, 45)).first,
        13 * 60 + 5,
      );
      expect(
        WorkSchedule.deadlineMinutes(monday, at(7, 13, 5)).first,
        13 * 60 + 6,
      );
      expect(WorkSchedule.deadlineMinutes(saturday, at(7, 7)).last, 13 * 60);
      expect(WorkSchedule.isValidDeadline(at(12, 13), at(7, 7)), isTrue);
      expect(WorkSchedule.isValidDeadline(at(12, 13, 1), at(7, 7)), isFalse);
      expect(WorkSchedule.canSetDeadlineOn(monday, at(7, 17)), isFalse);
      expect(WorkSchedule.canSetDeadlineOn(sunday, at(7, 7)), isFalse);
      expect(WorkSchedule.deadlineMinutes(sunday, at(7, 7)), isEmpty);
    },
  );

  testWidgets(
    'Deadline controls offer only future work dates and times',
    (tester) => withClock(Clock.fixed(at(7, 12, 45)), () async {
      DateTime? value;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => ProjectDeadlineField(
                value: value,
                onChanged: (deadline) => setState(() => value = deadline),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Time'), findsOneWidget);
      expect(find.text('Select date first'), findsOneWidget);
      await tester.tap(find.text('Choose date'));
      await tester.pumpAndSettle();
      final calendar = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(calendar.firstDate, DateTime(2026, 12, 7));
      expect(calendar.selectableDayPredicate!(DateTime(2026, 12, 13)), isFalse);
      Navigator.of(tester.element(find.byType(DatePickerDialog)))
          .pop(DateTime(2026, 12, 7));
      await tester.pumpAndSettle();
      expect(value, at(7, 17));
      await tester.tap(find.text('5:00 PM'));
      await tester.pumpAndSettle();
      final options = find.byType(DropdownButton<int>);
      final hours = tester.widget<DropdownButton<int>>(options.first);
      expect(hours.items!.map((item) => item.value), [13, 14, 15, 16, 17]);
      hours.onChanged!(13);
      await tester.pumpAndSettle();
      final minutes = tester.widget<DropdownButton<int>>(options.last);
      expect(minutes.items!.first.value, 13 * 60 + 5);
      await tester.tap(find.text('Set time'));
      await tester.pumpAndSettle();
      expect(value, at(7, 13, 5));
    }),
  );

  test('Project deadlines use Sri Lanka office close and exact overrides', () {
    final fridaysTask = TaskModel(
      title: 'Friday task',
      startDate: at(4, 8),
      endDate: at(4, 0),
    );
    final sundaysTask = TaskModel(
      title: 'Sunday task',
      startDate: at(6, 8),
      endDate: at(6, 0),
    );
    final active = project().copyWith(deadlineAt: at(8, 11, 45));
    expect(WorkSchedule.officeClose(DateTime(2026, 12, 5)), at(5, 13));
    expect(projectDeadlines(active, [sundaysTask]).taskAt, at(7, 17));
    final dates = projectDeadlines(active, [fridaysTask, sundaysTask]);
    expect(dates.taskAt, at(4, 17));
    expect(dates.projectAt, at(8, 11, 45));
    expect(dates.first, at(4, 17));
    ProjectPriority rank(DateTime now) => prioritizeProjects(
      [active],
      (_) => [fridaysTask],
      now: now,
    ).single.priority;
    expect(rank(at(4, 16, 59)), ProjectPriority.dueSoon);
    expect(rank(at(4, 17)), ProjectPriority.overdue);
  });

  testWidgets('Project card becomes overdue at the deadline without a reload', (
    tester,
  ) async {
    var now = at(7, 16, 59).add(const Duration(seconds: 59));
    await withClock(Clock(() => now), () async {
      final active = project().copyWith(deadlineAt: at(7, 17));
      await tester.pumpWidget(
        MaterialApp(
          home: ProjectDeadlineClock(
            builder: (_, now) => ProjectCard(
              project: active,
              tasks: const [],
              isAdmin: false,
              now: now,
            ),
          ),
        ),
      );
      expect(find.text('Project due today · 5:00 PM'), findsOneWidget);
      now = at(7, 17);
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text('Project overdue · Dec 7, 2026 · 5:00 PM'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  testWidgets(
    'Planned finish follows the latest task date even after completion',
    (tester) async {
      final active = project();
      final earlier = TaskModel(
        title: 'Design',
        startDate: at(8, 8),
        endDate: at(10, 0),
        assignedUserId: 'designer',
      );
      TaskModel review(String status) => TaskModel(
        title: 'Review',
        startDate: at(8, 8),
        endDate: at(12, 0),
        assignedUserId: 'reviewer',
        status: status,
      );
      Future<void> show(ProjectModel project, List<TaskModel> tasks) =>
          tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: ProjectCard(
                  project: project,
                  tasks: tasks,
                  isAdmin: false,
                  now: at(8, 9),
                ),
              ),
            ),
          );
      const saturday = 'Planned finish · Dec 12, 2026 · 1:00 PM';
      await show(active, [earlier, review('Not Started')]);
      expect(
        find.text('Next task due · Dec 10, 2026 · 5:00 PM'),
        findsOneWidget,
      );
      expect(find.text(saturday), findsOneWidget);
      await show(active, [earlier, review('Completed')]);
      expect(find.text(saturday), findsOneWidget);
      await show(active, [earlier]);
      expect(find.text(saturday), findsNothing);
      expect(
        find.text('Planned finish · Dec 10, 2026 · 5:00 PM'),
        findsOneWidget,
      );
      await show(active.copyWith(deadlineAt: at(12, 12)), [earlier]);
      expect(find.textContaining('Planned finish'), findsNothing);
      expect(
        find.text('Project due · Dec 12, 2026 · 12:00 PM'),
        findsOneWidget,
      );
    },
  );

  test('Active projects are ordered by urgency and working-day deadlines', () {
    final projects = [
      project().copyWith(id: 'normal'),
      project().copyWith(id: 'dueSoon'),
      project().copyWith(id: 'overdue'),
      project().copyWith(id: 'urgent', isUrgent: true),
    ];
    TaskModel due(int day, {String status = 'Not Started'}) => TaskModel(
      title: 'Task',
      startDate: at(day, 8),
      endDate: at(day, 17),
      status: status,
    );
    final tasks = {
      'normal': [due(8), due(1, status: 'Completed')],
      'dueSoon': [due(7)],
      'overdue': [due(3)],
      'urgent': [due(14)],
    };
    final ranked = prioritizeProjects(
      projects,
      (id) => tasks[id] ?? [],
      now: at(4, 12),
    );
    expect(ranked.map((entry) => entry.project.id), [
      'urgent',
      'overdue',
      'dueSoon',
      'normal',
    ]);
    expect(ranked.map((entry) => entry.priority), ProjectPriority.values);
  });

  testWidgets('Project filters and actions follow the current stage', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    await db.collection('projects').doc('p').set(project().toJson());
    await db.collection('users').doc('employee').set({
      'name': 'Employee',
      'isAdmin': true,
    });
    final auth = StreamController<User?>();
    final tasks = _StageTasks(db);
    final session = HomeDataProvider(
      authChanges: auth.stream,
      projects: ProjectService(firestore: db),
      tasks: tasks,
      users: UserService(firestore: db),
    );
    final router = createAppRouter(session, initialLocation: '/projects');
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
    final actions = find.byTooltip('Project actions');
    final all = find.widgetWithText(ChoiceChip, 'All');
    final urgent = find.widgetWithText(ChoiceChip, 'Urgent');
    expect(tester.widget<ChoiceChip>(all).selected, isTrue);
    expect(find.text('Project'), findsOneWidget);
    await tester.tap(urgent);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(urgent).selected, isTrue);
    expect(find.text('No urgent projects'), findsOneWidget);
    await db.collection('projects').doc('p').update({'isUrgent': true});
    await tester.pumpAndSettle();
    expect(find.text('Project'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Not Started'));
    await tester.pumpAndSettle();
    expect(find.text('Not Started Projects'), findsOneWidget);
    expect(find.text('Project'), findsOneWidget);
    await tester.tap(actions);
    await tester.pumpAndSettle();
    expect(find.text('Delete project'), findsOneWidget);
    await tester.tapAt(const Offset(4, 400));
    await tester.pumpAndSettle();
    tasks.updates.add({
      'p': [model('Ongoing', started: true)],
    });
    await tester.pumpAndSettle();
    expect(find.text('Project'), findsNothing);
    await tester.tap(find.text('Ongoing'));
    await tester.pumpAndSettle();
    expect(find.text('Project'), findsOneWidget);
    await tester.tap(actions);
    await tester.pumpAndSettle();
    expect(find.text('Edit project'), findsOneWidget);
    expect(find.text('Delete project'), findsNothing);
    await tester.tapAt(const Offset(4, 400));
    await tester.pumpAndSettle();
    tasks.updates.add({
      'p': [model('Completed', started: true)],
    });
    await tester.pumpAndSettle();
    expect(find.text('Project'), findsNothing);
    await tester.tap(find.text('Finished'));
    await tester.pumpAndSettle();
    expect(find.text('Project'), findsOneWidget);
    expect(actions, findsNothing);
    await tester.tap(find.text('Project'));
    await tester.pumpAndSettle();
    expect(find.text('Tasks'), findsOneWidget);
    expect(actions, findsNothing);
    await tester.ensureVisible(find.text('Task'));
    await tester.tap(find.text('Task'));
    await tester.pumpAndSettle();
    expect(find.text('Task completed'), findsOneWidget);
    expect(find.text('Reopen Task'), findsNothing);
    Navigator.of(tester.element(find.text('Task completed'))).pop();
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();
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
      const Duration(hours: 8),
    );
    expect(WorkSchedule.between(at(7, 0), at(7, 23)), const Duration(hours: 8));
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
      (12, 30, 13, 5),
      (15, 0, 15, 10),
    ]) {
      final start = at(7, hour, minute);
      final end = at(7, endHour, endMinute);
      expect(WorkSchedule.between(start, end), Duration.zero);
      expect(WorkSchedule.isWorking(start), isFalse);
      expect(
        WorkSchedule.isWorking(end.subtract(const Duration(minutes: 1))),
        isFalse,
      );
      expect(WorkSchedule.isWorking(end), isTrue);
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
          const Duration(hours: 4, minutes: 10),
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
          const Duration(hours: 8),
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
      'A started project and its running timer are preserved on delete',
      () async {
        await timers.start('p', 't', 'employee');
        await pumpEventQueue();
        now = at(7, 9);
        await expectLater(
          ProjectService(firestore: db).deleteProjectWithTasks('p'),
          throwsStateError,
        );
        final record = (await timers.watch().first).single;
        expect(record.endedAt, isNull);
        expect(record.workingTime(now: now), const Duration(hours: 1));
        expect(
          (await db.collection('taskTimers').doc('employee').get()).exists,
          isTrue,
        );
        expect((await task.get()).exists, isTrue);
        expect((await db.collection('projects').doc('p').get()).exists, isTrue);
      },
    );
    test(
      'Full project edit keeps live task state and closes a reassigned timer',
      () async {
        final projects = ProjectService(firestore: db);
        final original = await projects.getProjectById('p');
        final initialTasks = await TaskService(firestore: db).getTasksOnce('p');
        final initialTask = initialTasks.single;
        await timers.start('p', 't', 'employee');
        now = at(7, 9);
        await projects.saveProjectEdits(
          original: original,
          name: 'Urgent work',
          description: '',
          isUrgent: true,
          originalTasks: initialTasks,
          tasks: [
            TaskModel(
              id: 't',
              title: 'New plan',
              startDate: initialTask.startDate,
              endDate: initialTask.endDate,
              assignedUserId: 'new-employee',
            ),
          ],
          updateCompletion: false,
        );
        final saved = (await task.get()).data()!;
        expect(saved['status'], 'Ongoing');
        expect(saved['activeSessionId'], isNull);
        expect(saved['timeTrackingStarted'], isTrue);
        expect(
          (await timers.watch().first).single.endedAt?.toUtc(),
          now.toUtc(),
        );
        expect(
          (await db.collection('taskTimers').doc('employee').get()).exists,
          isFalse,
        );
        expect((await projects.getProjectById('p')).isUrgent, isTrue);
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
