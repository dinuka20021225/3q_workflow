import 'dart:async';

import 'package:_3q_workflow/models/daily_task_activity.dart';
import 'package:_3q_workflow/models/daily_team_report.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/task_completion.dart';
import 'package:_3q_workflow/models/task_time_entry.dart';
import 'package:_3q_workflow/models/work_schedule.dart';
import 'package:_3q_workflow/models/work_review.dart';
import 'package:_3q_workflow/pages/navigation_pages/daily_work_page.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/services/user_service.dart';
import 'package:_3q_workflow/services/workspace_service.dart';
import 'package:_3q_workflow/services/work_review_service.dart';
import 'package:_3q_workflow/widgets/daily_work_progress.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

class _GoalPreferences extends Fake implements SharedPreferencesAsync {
  final values = <String, String>{};

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  testWidgets('Daily working time fills the ring and celebrates once per day', (
    tester,
  ) async {
    final preferences = _GoalPreferences();
    final monday = DateTime.utc(2026, 12, 7);
    Widget summary(Duration workingTime, {DateTime? day, bool visible = true}) {
      final date = day ?? monday;
      return MaterialApp(
        home: Scaffold(
          body: TickerMode(
            enabled: visible,
            child: DailyWorkProgress(
              key: ValueKey(date),
              userId: 'member',
              day: date,
              workingTime: workingTime,
              completedTasks: 1,
              preferences: preferences,
            ),
          ),
        ),
      );
    }

    final worked = TaskTimeEntry.totalWorkingTime(
      [
        entry(start: at(7, 9, 55), end: at(7, 10, 20)),
        entry(id: 's2', taskId: 'other', start: at(7, 11), end: at(7, 11, 11)),
      ],
      day: monday,
      now: at(7, 14),
    );
    const goal = Duration(hours: 8);
    const celebration = 'Good job! Daily goal reached';
    await tester.pumpWidget(summary(worked));
    await tester.pumpAndSettle();
    expect(find.text('Working time · 21m / 8h'), findsOneWidget);
    expect(find.text('4%'), findsOneWidget);
    expect(
      tester
          .widget<CircularProgressIndicator>(
            find.byType(CircularProgressIndicator),
          )
          .value,
      closeTo(21 / 480, 0.001),
    );

    await tester.pumpWidget(summary(const Duration(hours: 7, minutes: 59)));
    await tester.pumpAndSettle();
    expect(find.text('99%'), findsOneWidget);
    expect(find.text(celebration), findsNothing);

    await tester.pumpWidget(summary(goal, visible: false));
    await tester.pumpAndSettle();
    expect(find.text(celebration), findsNothing);
    expect(preferences.values, isEmpty);

    await tester.pumpWidget(summary(goal));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text(celebration), findsOneWidget);
    final pulse = find.descendant(
      of: find.byType(DailyWorkProgress),
      matching: find.byType(ScaleTransition),
    );
    expect(tester.widget<ScaleTransition>(pulse).scale.value, greaterThan(1));
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.text('Working time · 8h / 8h'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text(celebration), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(summary(goal));
    await tester.pumpAndSettle();
    expect(find.text(celebration), findsNothing);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    final saturday = DateTime.utc(2026, 12, 12);
    await tester.pumpWidget(
      summary(const Duration(hours: 4, minutes: 45), day: saturday),
    );
    await tester.pumpAndSettle();
    expect(find.text(celebration), findsOneWidget);
    expect(find.text('Working time · 4h 45m / 4h 45m'), findsOneWidget);

    await tester.pumpWidget(
      summary(Duration.zero, day: DateTime.utc(2026, 12, 13)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Non-working day'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
    expect(find.text(celebration), findsNothing);
    expect(find.byIcon(Icons.check_rounded), findsNothing);
  });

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

  test('History keeps completion attribution after a task is reopened or reassigned', () {
    final monday = DateTime.utc(2026, 12, 7);
    final tuesday = DateTime.utc(2026, 12, 8);
    const originalAssignee = 'member';
    TaskCompletion record(DateTime time) => TaskCompletion(
      projectId: 'p',
      taskId: 't',
      departmentId: 'd',
      employeeId: originalAssignee,
      title: 'Prepare artwork',
      completedAt: time,
    );
    final history = [record(at(7, 14)), record(at(7, 15))];
    final now = at(8, 16);
    List<TaskModel> current(String? projectId) => [
      task(status: 'Ongoing', employee: 'head'),
    ];
    final historical = DailyTeamReport(
      projects: [project()],
      tasksFor: current,
      entries: const [],
      history: history,
      day: monday,
      now: now,
    );
    expect(historical.department('d').completed, 1);
    expect(historical.members('d')[originalAssignee]?.completed, 1);
    expect(historical.members('d')['head'], isNull);
    final activity = dailyTaskActivities(
      projects: const [],
      tasksFor: (_) => const [],
      entries: const [],
      history: history,
      userId: originalAssignee,
      day: monday,
      now: now,
    );
    expect(activity.single.completedToday, isTrue);
    expect(activity.single.title, 'Prepare artwork');
    final chart = DailyTeamReport(
      projects: [project()],
      tasksFor: current,
      entries: const [],
      history: history,
      day: tuesday,
      now: now,
    );
    expect(chart.department('d').due, 1);
    expect(chart.department('d').doneDue, 0);
    expect(chart.department('d').completed, 0);
  });

  test('Review changes follow the person who submitted each round', () {
    final dayStart = at(8, 0);
    final dayEnd = at(9, 0);
    final review = EmployeeTaskReview(
      events: [
        ReviewEvent(ReviewEventType.submitted, 'first', at(7, 15), null),
        ReviewEvent(
          ReviewEventType.changesRequested,
          'head',
          at(8, 9),
          'Revise',
        ),
        ReviewEvent(ReviewEventType.submitted, 'second', at(8, 10), null),
        ReviewEvent(
          ReviewEventType.changesRequested,
          'owner',
          at(8, 11),
          'Update',
        ),
        ReviewEvent(ReviewEventType.submitted, 'first', dayEnd, null),
      ],
      employeeId: 'first',
      dayStart: dayStart,
      dayEnd: dayEnd,
    );
    expect(review.submissions, 1);
    expect(review.submissionsOnDay, 0);
    expect(review.changeRequests, 1);
    expect(review.changeRequestsOnDay, 1);
    expect(review.events.last.comment, 'Revise');
  });

  testWidgets(
    'Team project progress and employee search share the selected date and role scope',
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
      for (final uid in ['head', 'member']) {
        await workspace.members.doc(uid).set({'departmentId': 'd'});
      }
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
      final now = DateTime.now();
      final today = WorkSchedule.date(WorkSchedule.local(now));
      final pastMonday = today.subtract(Duration(days: today.weekday + 6));
      final pastStart = pastMonday
          .add(const Duration(hours: 8))
          .subtract(WorkSchedule.offset);
      await db.collection('projects').doc('p').set({
        ...project().toJson(),
        'createdAt': pastStart,
        'reviewRequired': true,
        'reviewStatus': 'approved',
        'completedDate': now,
      });
      await db.collection('projects').doc('sales-project').set({
        ...project().toJson(),
        'projectName': 'Sales project',
        'departmentId': 'other',
        'createdAt': now,
      });
      await db.collection('projects').doc('p').collection('tasks').doc('t').set(
        {
          ...task(status: 'Completed', completed: now).toJson(),
          'departmentId': 'd',
          'reviewStatus': 'approved',
          'reviewEventId': 'approved-event',
          'lastUpdated': now,
        },
      );
      await db.doc('projects/p/tasks/t/reviewEvents/submitted-event').set({
        'action': 'submitted',
        'actorId': 'member',
        'at': pastStart.add(const Duration(hours: 1)),
      });
      await db.doc('projects/p/tasks/t/reviewEvents/head-feedback').set({
        'action': 'changesRequested',
        'actorId': 'head',
        'comment': 'Update the layout.',
        'at': pastStart.add(const Duration(hours: 2)),
      });
      await db.doc('projects/p/tasks/t/reviewEvents/resubmission').set({
        'action': 'submitted',
        'actorId': 'member',
        'at': pastStart.add(const Duration(hours: 3)),
      });
      await db.doc('projects/p/tasks/t/reviewEvents/head-approved').set({
        'action': 'headApproved',
        'actorId': 'head',
        'at': pastStart.add(const Duration(hours: 4)),
      });
      await db.doc('projects/p/tasks/t/reviewEvents/owner-feedback').set({
        'action': 'changesRequested',
        'actorId': 'owner',
        'comment': 'Revise the final heading.',
        'at': pastStart.add(const Duration(days: 1)),
      });
      await db.doc('projects/p/tasks/t/reviewEvents/latest-submission').set({
        'action': 'submitted',
        'actorId': 'member',
        'at': WorkSchedule.atMinute(today, 0),
      });
      await db.doc('projects/p/tasks/t/reviewEvents/approved-event').set({
        'action': 'ownerApproved',
        'actorId': 'owner',
        'at': now,
      });
      await db.collection('taskTimeEntries').doc('s').set({
        'projectId': 'p',
        'taskId': 't',
        'employeeId': 'member',
        'departmentId': 'd',
        'startedAt': now.subtract(const Duration(minutes: 1)),
        'endedAt': now,
      });
      await db.collection('taskTimeEntries').doc('past-session').set({
        'projectId': 'p',
        'taskId': 't',
        'employeeId': 'member',
        'departmentId': 'd',
        'startedAt': pastStart,
        'endedAt': pastStart.add(const Duration(hours: 1)),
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
      expect(find.text('2 members'), findsOneWidget);
      expect(find.byType(DailyWorkProgress), findsNothing);
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Sales'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('1 of 2 projects finished'), findsOneWidget);

      final calendar = find.byIcon(Icons.calendar_today_outlined);
      final localizations = MaterialLocalizations.of(tester.element(calendar));
      Future<void> selectDate(DateTime day) async {
        await tester.tap(calendar);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byTooltip(localizations.inputDateModeButtonLabel),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byType(DatePickerDialog),
            matching: find.byType(EditableText),
          ),
          localizations.formatCompactDate(day),
        );
        await tester.tap(find.text(localizations.okButtonLabel));
        await tester.pumpAndSettle();
      }

      await selectDate(pastMonday);
      expect(find.text('0 of 1 projects finished'), findsOneWidget);
      expect(find.text('0 completed · 1h tracked'), findsOneWidget);
      final search = find.widgetWithText(TextField, 'Search by name or email');
      await tester.enterText(search, 'MEMBER@EXAMPLE');
      await tester.pumpAndSettle();
      expect(find.text('Assembly\nmember@example.test'), findsOneWidget);
      await tester.tap(find.text('member'));
      await tester.pumpAndSettle();
      expect(find.text('Employee activity'), findsOneWidget);
      expect(
        find.text(localizations.formatFullDate(pastMonday)),
        findsOneWidget,
      );
      expect(find.text('Prepare artwork'), findsOneWidget);
      expect(find.text('2 submissions'), findsOneWidget);
      expect(find.text('1 change request'), findsOneWidget);
      expect(find.text('2 submissions · 1 change request'), findsOneWidget);
      expect(find.text('1h of 8h tracked'), findsOneWidget);
      expect(find.text('13%'), findsOneWidget);
      expect(find.text('0 tasks completed'), findsOneWidget);
      await tester.tap(find.text('Review history'));
      await tester.pumpAndSettle();
      expect(find.text('Update the layout.'), findsOneWidget);
      expect(find.text('Resubmitted for review'), findsOneWidget);
      expect(find.text('Revise the final heading.'), findsNothing);

      await selectDate(pastMonday.add(const Duration(days: 1)));
      expect(find.text('0 submissions'), findsOneWidget);
      expect(find.text('1 change request'), findsOneWidget);
      expect(find.text('2 submissions · 2 change requests'), findsOneWidget);
      expect(find.text('Prepare artwork'), findsOneWidget);

      await selectDate(pastMonday.add(const Duration(days: 6)));
      expect(find.text('Day off'), findsOneWidget);
      expect(find.text('No activity for this day.'), findsOneWidget);
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(find.text('1 task completed'), findsOneWidget);
      expect(find.text('1 submission'), findsOneWidget);
      expect(find.text('0 change requests'), findsOneWidget);
      expect(find.text('3 submissions · 2 change requests'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        find.text(localizations.formatMediumDate(pastMonday)),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      await tester.enterText(search, 'other@');
      await tester.pumpAndSettle();
      expect(find.text('Sales\nother@example.test'), findsOneWidget);
      await tester.tap(find.text('other'));
      await tester.pumpAndSettle();
      expect(find.text('No activity for this day.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Assembly'));
      await tester.pumpAndSettle();
      expect(find.text('0 of 1 projects finished'), findsOneWidget);
      expect(find.text('0 completed · 1h tracked'), findsOneWidget);
      expect(find.text('head'), findsOneWidget);
      expect(find.text('member'), findsOneWidget);
      expect(find.text('other'), findsNothing);
      expect(find.byType(ExpansionTile), findsNothing);
      await tester.binding.setSurfaceSize(const Size(360, 420));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpAndSettle();
      final member = find.widgetWithText(ListTile, 'member');
      final roster = find.descendant(
        of: find.byType(ListView),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      await tester.scrollUntilVisible(member, 80, scrollable: roster);
      await tester.pumpAndSettle();
      final rosterOffset = tester
          .state<ScrollableState>(roster)
          .position
          .pixels;
      expect(rosterOffset, greaterThan(0));
      await tester.tap(member);
      await tester.pumpAndSettle();
      expect(find.text('Employee activity'), findsOneWidget);
      expect(
        find.text(localizations.formatFullDate(pastMonday)),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Prepare artwork'),
        80,
        scrollable: roster,
      );
      expect(find.text('Prepare artwork'), findsOneWidget);
      expect(find.text('Worked on this day · Now completed'), findsOneWidget);
      expect(find.text('Time on this day · 1h'), findsOneWidget);
      expect(find.text('Complete'), findsNothing);
      expect(find.text('Submit Day'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(roster).position.pixels,
        rosterOffset,
      );
      expect(find.text('Prepare artwork'), findsNothing);
      tester.state<ScrollableState>(roster).position.jumpTo(0);
      await tester.binding.setSurfaceSize(null);
      await tester.pumpAndSettle();
      expect(find.text('0 of 1 projects finished'), findsOneWidget);

      await tester.ensureVisible(find.text('Today'));
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 1 projects finished'), findsOneWidget);
      expect(find.textContaining('1 completed ·'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Today'), findsNothing);
      expect(find.textContaining('1 completed ·'), findsOneWidget);

      await tester.tap(find.text('Assembly'));
      await tester.pumpAndSettle();
      await selectDate(pastMonday);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('0 completed · 1h tracked'), findsOneWidget);
      expect(find.textContaining('1 completed ·'), findsNothing);
      auth.add(_User('head'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(Tab, 'Team'));
      await tester.pumpAndSettle();
      await tester.enterText(search, 'other@');
      await tester.pumpAndSettle();
      expect(find.text('No employees match your search.'), findsOneWidget);
      await tester.enterText(search, 'member@');
      await tester.pumpAndSettle();
      expect(find.text('Assembly\nmember@example.test'), findsOneWidget);
      auth.add(_User('member'));
      await tester.pumpAndSettle();
      expect(search, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test('Project progress uses Colombo midnight and final project approval', () {
    final day = DateTime.utc(2026, 12, 8);
    final start = WorkSchedule.atMinute(day, 0);
    final end = WorkSchedule.atMinute(day, 24 * 60);
    final before = start.subtract(const Duration(seconds: 1));
    ProjectModel sample(
      String id,
      String department,
      DateTime createdAt, {
      DateTime? completedAt,
      bool legacy = false,
    }) => ProjectModel(
      id: id,
      projectName: id,
      projectDescription: '',
      createdById: 'head',
      createdByName: 'Head',
      departmentId: department,
      createdAt: createdAt,
      reviewRequired: !legacy,
      review: completedAt == null ? null : ReviewState.approved,
      completedDate: completedAt,
    );
    final report = DailyTeamReport(
      projects: [
        sample('old', 'design', before, completedAt: before),
        sample('midnight', 'design', before, completedAt: start),
        sample('new', 'design', start),
        sample('finished-tomorrow', 'sales', before, completedAt: end),
        sample('created-tomorrow', 'sales', end),
        sample('legacy', 'sales', before, legacy: true),
        sample('tasks-approved-only', 'sales', before),
      ],
      tasksFor: (id) => [
        if (id == 'legacy' || id == 'tasks-approved-only')
          task(status: 'Completed', completed: at(8, 12)),
      ],
      entries: const [],
      history: const [],
      day: day,
      now: at(9, 9),
    );
    expect(report.projectsTotal.total, 5);
    expect(report.projectsTotal.finished, 2);
    expect(report.projectsForDepartment('design').total, 2);
    expect(report.projectsForDepartment('design').finished, 1);
    expect(report.projectsForDepartment('sales').total, 3);
    expect(report.projectsForDepartment('sales').finished, 1);
    expect(report.projectsForDepartment('empty').total, 0);
  });

  for (final uid in ['member', 'head']) {
    testWidgets(
      '$uid starts, pauses, resumes and submits from Today without a checklist',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final db = FakeFirebaseFirestore();
        final workspace = WorkspaceService(firestore: db);
        await workspace.departments.doc('d').set({
          'name': 'Assembly',
          'headUid': 'head',
        });
        await workspace.ownership.set({'ownerUid': 'owner'});
        await workspace.members.doc(uid).set({'departmentId': 'd'});
        await db.collection('users').doc(uid).set({
          'name': uid,
          'departmentId': 'd',
          'email': '$uid@example.test',
        });
        final today = WorkSchedule.date(WorkSchedule.local(DateTime.now()));
        final pastMonday = today.subtract(Duration(days: today.weekday + 6));
        final pastStart = WorkSchedule.atMinute(pastMonday, 8 * 60);
        await db.collection('projects').doc('p').set({
          ...project().toJson(),
          'createdAt': pastStart,
        });
        final ref = db
            .collection('projects')
            .doc('p')
            .collection('tasks')
            .doc('t');
        await ref.set({...task(employee: uid).toJson(), 'departmentId': 'd'});
        await db.doc('taskTimeEntries/old-session').set({
          'projectId': 'p',
          'taskId': 't',
          'employeeId': uid,
          'departmentId': 'd',
          'startedAt': pastStart,
          'endedAt': pastStart.add(const Duration(hours: 1)),
        });
        await ref.parent.doc('reviewed').set({
          ...TaskModel(
            title: 'Previously reviewed artwork',
            startDate: pastMonday,
            endDate: pastMonday,
            status: 'Completed',
            assignedUserId: uid,
            actualEndDate: pastStart.add(const Duration(hours: 2)),
          ).toJson(),
          'departmentId': 'd',
          'reviewStatus': 'approved',
          'reviewEventId': 'old-review',
        });
        await ref.parent
            .doc('reviewed')
            .collection('reviewEvents')
            .doc('submitted')
            .set({
              'actorId': uid,
              'action': 'submitted',
              'at': pastStart.add(const Duration(hours: 1)),
            });
        final future = DateTime.now().add(const Duration(days: 10));
        await ref.parent.doc('upcoming').set({
          ...TaskModel(
            title: 'Future artwork',
            startDate: future,
            endDate: future,
            assignedUserId: uid,
          ).toJson(),
          'departmentId': 'd',
        });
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
            child: MaterialApp(home: DailyWorkPage(team: uid == 'member')),
          ),
        );
        auth.add(_User(uid));
        await tester.pumpAndSettle();
        expect(find.byType(DailyWorkProgress), findsOneWidget);
        if (uid == 'head') {
          await tester.tap(find.widgetWithText(Tab, 'Team'));
          await tester.pumpAndSettle();
          expect(find.text('Assembly'), findsOneWidget);
          await tester.tap(find.widgetWithText(Tab, 'My Work'));
          await tester.pumpAndSettle();
        } else {
          expect(find.byType(TabBar), findsNothing);
        }
        final personalScroll = find.descendant(
          of: find.byKey(const ValueKey('personal-work-scroll')),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        );
        await tester.scrollUntilVisible(
          find.text('Upcoming (1)'),
          100,
          scrollable: personalScroll,
        );
        expect(find.text('Upcoming (1)'), findsOneWidget);
        expect(find.text('Future artwork'), findsNothing);
        expect(find.text('Add work'), findsNothing);
        expect(find.text('Submit Day'), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        await tester.scrollUntilVisible(
          find.text('Prepare artwork'),
          -120,
          scrollable: personalScroll,
        );
        expect(find.text('Prepare artwork'), findsOneWidget);
        Future<void> press(String label) async {
          await tester.scrollUntilVisible(
            find.text(label),
            label == 'Start' ? 100 : -100,
            scrollable: personalScroll,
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
        tester.state<ScrollableState>(personalScroll).position.jumpTo(0);
        await tester.pumpAndSettle();
        final calendar = find.byIcon(Icons.calendar_today_outlined);
        final localizations = MaterialLocalizations.of(
          tester.element(calendar),
        );
        await tester.tap(calendar);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byTooltip(localizations.inputDateModeButtonLabel),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byType(DatePickerDialog),
            matching: find.byType(EditableText),
          ),
          localizations.formatCompactDate(pastMonday),
        );
        await tester.tap(find.text(localizations.okButtonLabel));
        await tester.pumpAndSettle();
        expect(find.text('Working time · 1h / 8h'), findsOneWidget);
        expect(find.text('13%'), findsOneWidget);
        expect(find.text('Pause'), findsNothing);
        expect(find.text('Start'), findsNothing);
        expect(find.text('Submit for review'), findsNothing);
        expect(find.text('Upcoming (1)'), findsNothing);
        await tester.scrollUntilVisible(
          find.text('Review history'),
          80,
          scrollable: personalScroll,
        );
        expect(find.text('1 submission · 0 change requests'), findsOneWidget);
        tester.state<ScrollableState>(personalScroll).position.jumpTo(0);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'Today'));
        await tester.pumpAndSettle();
        await press('Pause');
        expect((await ref.get()).data()!['activeSessionId'], isNull);
        await press('Resume');
        expect((await ref.get()).data()!['activeSessionId'], isNotNull);
        await press('Submit for review');
        var submitted = (await ref.get()).data()!;
        expect(submitted['status'], 'Ongoing');
        expect(
          submitted['reviewStatus'],
          uid == 'head' ? 'ownerPending' : 'headPending',
        );
        expect((await db.collection('taskCompletions').get()).docs, isEmpty);
        expect(submitted['activeSessionId'], isNull);
        expect(
          find.text(
            uid == 'head' ? 'Pending Owner Approval' : 'Pending Head Review',
          ),
          findsOneWidget,
        );
        final reviews = WorkReviewService(db);
        if (uid == 'member') {
          await reviews.apply(
            projectId: 'p',
            taskId: 't',
            actorId: 'head',
            expectedEventId: submitted['reviewEventId'] as String,
            action: ReviewAction.approve,
          );
          submitted = (await ref.get()).data()!;
          expect(submitted['reviewStatus'], 'ownerPending');
        }
        await reviews.apply(
          projectId: 'p',
          taskId: 't',
          actorId: 'owner',
          expectedEventId: submitted['reviewEventId'] as String,
          action: ReviewAction.approve,
        );
        await tasks.refresh();
        await tester.pumpAndSettle();
        expect((await ref.get()).data()!['status'], 'Completed');
        expect(session.stageFor(session.projects.single).label, 'Ongoing');
        final records = (await db.collection('taskCompletions').get()).docs;
        expect(records.single.data()['employeeId'], uid);
        expect(records.single.data()['taskId'], 't');
        expect(
          (await db.collection('taskTimers').doc(uid).get()).exists,
          false,
        );
        expect(find.text('Completed today'), findsOneWidget);
        expect(find.byType(Checkbox), findsNothing);
        expect((await db.collection('dailyWork').get()).docs, isEmpty);
        await expectLater(
          TaskService(firestore: db).updateTaskStatus(
            projectId: 'p',
            taskId: 't',
            status: 'Ongoing',
            updateProject: uid == 'head',
          ),
          throwsStateError,
        );
        expect((await records.single.reference.get()).exists, isTrue);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
