import 'package:_3q_workflow/models/task_model.dart';
import 'package:_3q_workflow/models/task_schedule.dart';
import 'package:_3q_workflow/exceptions/auth_exception.dart';
import 'package:go_router/go_router.dart';
import 'package:_3q_workflow/models/project_model.dart';
import 'package:_3q_workflow/models/user_model.dart';
import 'package:_3q_workflow/models/note_model.dart';
import 'package:_3q_workflow/models/input_validation.dart';
import 'package:_3q_workflow/services/project_service.dart';
import 'package:_3q_workflow/services/task_service.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/services/user_service.dart';
import 'package:_3q_workflow/services/workspace_service.dart';
import 'package:_3q_workflow/services/note_service.dart';
import 'package:_3q_workflow/widgets/helper_function.dart';
import 'package:_3q_workflow/widgets/home_page_drawer.dart';
import 'package:_3q_workflow/widgets/pending_confirmation.dart';
import 'package:_3q_workflow/widgets/project_card.dart';
import 'package:_3q_workflow/widgets/project_form.dart';
import 'package:_3q_workflow/widgets/workspace_role_ring.dart';
import 'package:_3q_workflow/widgets/daily_work_progress.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:_3q_workflow/routers/router.dart';
import 'package:_3q_workflow/pages/auth_pages/signin_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/edit_task_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/add_task_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/ongoing_project_nested_pages/project_detail_page.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clock/clock.dart';
// calendar_date_picker2 looks up the Flutter Material localization type.
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    as flutter
    show DefaultMaterialLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'dart:async';

class _Credential extends Fake implements UserCredential {}

class _User extends Fake implements User {
  @override
  String get uid => 'user-id';

  @override
  String get email => 'user@example.com';

  @override
  bool get emailVerified => false;
}

class _Auth extends Fake implements FirebaseAuth {
  @override
  User? get currentUser => _User();
  String? email;
  String? password;
  String? errorCode;
  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    this.email = email;
    this.password = password;
    if (errorCode != null) throw FirebaseAuthException(code: errorCode!);
    return _Credential();
  }
}

class _DelayedLogin extends AuthService {
  final result = Completer<UserCredential>();
  String? password;
  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    this.password = password;
    return result.future;
  }
}

class _NewUser extends _User {
  bool deleted = false;
  @override
  Future<void> delete() async {
    deleted = true;
  }
}

class _NewCredential extends _Credential {
  final User account;
  _NewCredential(this.account);
  @override
  User get user => account;
}

class _RegistrationAuth extends _Auth {
  final account = _NewUser();
  bool signedOut = false;
  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async => _NewCredential(account);
  @override
  Future<void> signOut() async {
    signedOut = true;
  }
}

class _Projects extends ProjectService {
  _Projects(FirebaseFirestore firestore) : super(firestore: firestore);

  int subscriptions = 0;

  @override
  Stream<List<ProjectModel>> getProjectsStream() {
    subscriptions++;
    return super.getProjectsStream();
  }
}

class _Tasks extends TaskService {
  _Tasks(FirebaseFirestore firestore) : super(firestore: firestore);

  int subscriptions = 0;
  final updates = StreamController<Map<String, List<TaskModel>>>.broadcast();

  @override
  Stream<Map<String, List<TaskModel>>> getTasksByProjectStream() async* {
    subscriptions++;
    yield await super.getTasksByProjectStream().first;
    // The Firestore fake only emits nested writes to path-specific queries.
    yield* updates.stream;
  }
}

class _Users extends UserService {
  _Users(FirebaseFirestore firestore) : super(firestore: firestore);

  int subscriptions = 0;

  @override
  Stream<List<UserModel>> getUsersStream() {
    subscriptions++;
    return super.getUsersStream();
  }
}

class _WorkspaceWithAssignmentRetry extends WorkspaceService {
  _WorkspaceWithAssignmentRetry(FirebaseFirestore db) : super(firestore: db);

  bool _failMember = true;

  @override
  Future<void> assignEmployee(
    String departmentId,
    String uid, {
    bool asHead = false,
  }) async {
    if (uid == 'studio-member' && _failMember) {
      _failMember = false;
      throw StateError('Assignment needs a retry');
    }
    await super.assignEmployee(departmentId, uid, asHead: asHead);
  }
}

TaskModel task({
  String? id,
  String status = 'Not Started',
  DateTime? actualEndDate,
}) => TaskModel(
  id: id,
  title: 'Task',
  startDate: DateTime(2026, 12, 1),
  endDate: DateTime(2026, 12, 5),
  status: status,
  actualEndDate: actualEndDate,
);
UserModel user() => UserModel(
  id: 'user-id',
  name: 'User',
  email: 'user@example.com',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);
ProjectModel project() => ProjectModel(
  projectName: 'Project',
  projectDescription: 'Description',
  createdById: 'user-id',
  createdByName: 'User',
);

void main() {
  testWidgets('Project card shows you only to its creator', (tester) async {
    final original = project().copyWith(createdByName: '  Dinuka  ');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              ProjectCard(
                project: original,
                tasks: const [],
                isAdmin: false,
                viewerId: 'user-id',
              ),
              ProjectCard(
                project: original,
                tasks: const [],
                isAdmin: false,
                viewerId: 'other',
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Created by you'), findsOneWidget);
    expect(find.text('Created by Dinuka'), findsOneWidget);
  });

  testWidgets(
    'An unassigned account sees real directory entries until assigned',
    (tester) async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc('user-id').set(user().toJson());
      await db.doc('workspace/ownership').set({'ownerUid': 'boss'});
      await db.doc('users/boss').set({
        'name': 'Office Owner',
        'email': 'private@example.test',
      });
      await db.doc('userDirectory/boss').set({'name': 'Office Owner'});
      await db.collection('userDirectory').doc('other').set({
        'name': 'Existing Employee',
      });
      final auth = StreamController<User?>();
      final projects = _Projects(db);
      final directory = _Users(db);
      final session = HomeDataProvider(
        authChanges: auth.stream,
        workspace: WorkspaceService(firestore: db),
        projects: projects,
        users: directory,
        tasks: TaskService(firestore: db),
      );
      final router = createAppRouter(session, initialLocation: '/main');
      final appearance = ValueNotifier(ThemeMode.light);
      final light = ThemeData.light();
      // Reproduce dark cards paired with the previous light text styles.
      final dark = ThemeData.dark().copyWith(textTheme: light.textTheme);
      addTearDown(() async {
        appearance.dispose();
        router.dispose();
        session.dispose();
        await auth.close();
      });
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: session,
          child: ValueListenableBuilder(
            valueListenable: appearance,
            builder: (_, mode, _) => MaterialApp.router(
              routerConfig: router,
              themeMode: mode,
              theme: light,
              darkTheme: dark,
            ),
          ),
        ),
      );
      auth.add(_User());
      await tester.pumpAndSettle();
      expect(find.text('Department assignment pending'), findsOneWidget);
      expect(
        find.textContaining('Your dashboard will show projects'),
        findsOneWidget,
      );
      expect(find.text('Workspace access'), findsNothing);
      expect(projects.subscriptions, 0);
      expect(directory.subscriptions, 0);
      router.go('/create');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(Tab, 'Project'), findsNothing);
      expect(find.textContaining('You can create notes once'), findsOneWidget);
      router.go('/finished');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Finished projects will appear'),
        findsOneWidget,
      );
      router.go('/users');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Existing');
      await tester.pumpAndSettle();
      expect(find.text('Existing Employee'), findsOneWidget);
      router.go('/main');
      await tester.pumpAndSettle();
      unawaited(router.push<void>('/profile'));
      await tester.pumpAndSettle();
      expect(find.text('Profile'), findsOneWidget);
      expect(find.byTooltip('Unassigned'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      await db.collection('departments').doc('assembly').set({
        'name': 'Assembly',
      });
      await db.collection('users').doc('user-id').update({
        'departmentId': 'assembly',
      });
      await db.collection('memberships').doc('user-id').set({
        'departmentId': 'assembly',
      });
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Department assignment pending'), findsNothing);
      expect(
        find.textContaining('Your dashboard will show projects'),
        findsNothing,
      );
      router.go('/create');
      await tester.pumpAndSettle();
      expect(find.text('Notes'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Project'), findsNothing);
      router.go('/users');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Office');
      await tester.pumpAndSettle();
      expect(find.text('Office Owner'), findsOneWidget);
      expect(find.text('Owner'), findsOneWidget);
      expect(find.text('private@example.test'), findsNothing);
      expect(session.users.any((user) => user.id == 'boss'), isFalse);
      await db.doc('departments/assembly').update({'headUid': 'user-id'});
      await tester.pumpAndSettle();
      expect(session.access?.head, isTrue);
      expect(find.text('Office Owner'), findsOneWidget);
      expect(find.text('private@example.test'), findsNothing);
      await db.doc('userDirectory/boss').update({
        'name': 'New Owner Display Name',
      });
      await tester.enterText(find.byType(TextField), 'New Owner');
      await tester.pumpAndSettle();
      expect(find.text('New Owner Display Name'), findsOneWidget);
      for (final (mode, theme) in [
        (ThemeMode.dark, dark),
        (ThemeMode.light, light),
      ]) {
        appearance.value = mode;
        await tester.pumpAndSettle();
        final name = tester.widget<Text>(find.text('New Owner Display Name'));
        final role = tester.widget<Text>(find.text('Owner'));
        expect(name.style?.color, theme.colorScheme.onSurface);
        expect(role.style?.color, theme.colorScheme.onSurfaceVariant);
      }
    },
  );

  testWidgets('The Project tab can create a department and assign its team', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = FakeFirebaseFirestore();
    final workspace = _WorkspaceWithAssignmentRetry(db);
    await workspace.ownership.set({'ownerUid': 'user-id'});
    await db.collection('users').doc('user-id').set(user().toJson());
    await workspace.departments.doc('archived').set({
      'name': 'Archived department',
      'archived': true,
    });
    for (final (id, name, department) in [
      ('studio-lead', 'Studio Lead', null),
      ('studio-member', 'Studio Member', null),
      ('assigned', 'Already Assigned', 'archived'),
    ]) {
      await db.collection('users').doc(id).set({
        ...user().toJson(),
        'name': name,
        'departmentId': department,
      });
    }
    final auth = StreamController<User?>();
    final session = HomeDataProvider(
      authChanges: auth.stream,
      workspace: workspace,
      projects: ProjectService(firestore: db),
      users: UserService(firestore: db),
      tasks: TaskService(firestore: db),
    );
    final router = createAppRouter(session, initialLocation: '/create');
    addTearDown(() async {
      router.dispose();
      session.dispose();
      await auth.close();
    });
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: session,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    auth.add(_User());
    await tester.pumpAndSettle();

    final createDepartment = find.ancestor(
      of: find.text('Create department'),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    unawaited(router.push<void>('/departments'));
    await tester.pumpAndSettle();
    expect(find.text('No departments yet'), findsOneWidget);
    expect(find.text('Archived department'), findsNothing);
    await tester.tap(createDepartment);
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Create your first department'), findsOneWidget);
    expect(find.text('Create Project'), findsNothing);
    await tester.tap(find.widgetWithText(Tab, 'Note'));
    await tester.pumpAndSettle();
    expect(find.text('No notes yet'), findsOneWidget);
    await tester.tap(find.widgetWithText(Tab, 'Project'));
    await tester.pumpAndSettle();

    await tester.tap(createDepartment);
    await tester.pumpAndSettle();
    await tester.tap(createDepartment);
    await tester.pumpAndSettle();
    expect(find.text('Enter a department name'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '  Studio  ');
    await tester.tap(find.text('Choose members'));
    await tester.pumpAndSettle();
    expect(find.text('Already Assigned'), findsNothing);
    expect(find.text('User'), findsNothing);
    await tester.tap(find.text('Studio Member'));
    await tester.tap(find.text('Studio Lead'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose head'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Studio Lead'));
    await tester.pumpAndSettle();
    expect(find.text('Members (1)'), findsOneWidget);
    await tester.tap(createDepartment);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Could not assign Studio Member'),
      findsOneWidget,
    );
    final department =
        (await workspace.departments.where('archived', isEqualTo: false).get())
            .docs
            .single;
    expect(department.data()['name'], 'Studio');
    expect(department.data()['headUid'], 'studio-lead');
    expect(
      (await workspace.members.doc('studio-lead').get())
          .data()?['departmentId'],
      department.id,
    );
    expect(
      (await workspace.members.doc('studio-member').get()).exists,
      isFalse,
    );
    await tester.ensureVisible(find.text('Retry assignments'));
    await tester.tap(find.text('Retry assignments'));
    await tester.pumpAndSettle();
    expect(
      (await workspace.departments.where('archived', isEqualTo: false).get())
          .docs
          .single
          .id,
      department.id,
    );
    expect(
      (await workspace.members.doc('studio-member').get())
          .data()?['departmentId'],
      department.id,
    );
    expect(
      (await db.collection('users').doc('studio-member').get())
          .data()?['departmentId'],
      department.id,
    );
    expect(find.text('Create your first department'), findsNothing);
    expect(find.text('Studio'), findsOneWidget);

    unawaited(router.push<void>('/departments'));
    await tester.pumpAndSettle();
    expect(find.text('Department head'), findsOneWidget);
    expect(find.text('Studio Lead'), findsOneWidget);
    expect(find.text('Members (1)'), findsOneWidget);
    expect(find.text('Studio Member'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Add Task'));
    await tester.tap(find.text('Add Task'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AddTaskPage>(find.byType(AddTaskPage)).departmentId,
      department.id,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Owner can create, edit, reprioritize, and delete a project',
    (tester) => withClock(Clock.fixed(DateTime.utc(2026, 12, 3)), () async {
      final db = FakeFirebaseFirestore();
      final workspace = WorkspaceService(firestore: db);
      await workspace.ownership.set({'ownerUid': 'user-id'});
      await db.collection('users').doc('user-id').set(user().toJson());
      await workspace.departments.doc('assembly').set({
        'name': 'Assembly',
        'headUid': 'lead',
      });
      for (final (id, name, department) in [
        ('lead', 'Assembly Lead', 'assembly'),
        ('member', 'Assembly Member', 'assembly'),
        ('other', 'Other Employee', 'other'),
      ]) {
        await db.collection('users').doc(id).set({
          ...user().toJson(),
          'name': name,
          'departmentId': department,
        });
        await workspace.members.doc(id).set({'departmentId': department});
      }
      final auth = StreamController<User?>();
      final taskFeed = _Tasks(db);
      final session = HomeDataProvider(
        authChanges: auth.stream,
        workspace: workspace,
        projects: _Projects(db),
        users: _Users(db),
        tasks: taskFeed,
      );
      final router = createAppRouter(session, initialLocation: '/create');
      addTearDown(() async {
        router.dispose();
        session.dispose();
        await auth.close();
        await taskFeed.updates.close();
      });
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: session,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      auth.add(_User());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add Task'));
      await tester.tap(find.text('Add Task'));
      await tester.pumpAndSettle();
      expect(find.byType(AddTaskPage), findsNothing);
      await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Assembly').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add Task'));
      await tester.tap(find.text('Add Task'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Assign User'));
      await tester.pumpAndSettle();
      expect(find.text('Assembly Lead'), findsOneWidget);
      expect(find.text('Assembly Member'), findsOneWidget);
      expect(find.text('Other Employee'), findsNothing);
      await tester.tap(find.text('Assembly Lead'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Assembly Lead'), findsOneWidget);

      Navigator.of(tester.element(find.byType(AddTaskPage))).pop(task());
      await tester.pumpAndSettle();
      expect(find.byType(ProjectForm), findsOneWidget);
      expect(find.text('Project Description (optional)'), findsOneWidget);
      expect(
        find.text('Planned finish · Dec 5, 2026 · 1:00 PM'),
        findsOneWidget,
      );
      await tester.enterText(
        find.byType(TextFormField).first,
        'Studio project',
      );
      final urgentSwitch = find.widgetWithText(
        SwitchListTile,
        'Urgent project',
      );
      await tester.ensureVisible(urgentSwitch);
      await tester.tap(urgentSwitch);
      await tester.pumpAndSettle();
      final chooseDate = find.text('Choose date');
      await tester.ensureVisible(chooseDate);
      await tester.tap(chooseDate);
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(DatePickerDialog)))
          .pop(DateTime(2026, 12, 5));
      await tester.pumpAndSettle();
      expect(find.text('1:00 PM'), findsOneWidget);
      final save = find.text('Create Project');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      final created = (await db.collection('projects').get()).docs.single;
      expect(created.data()['projectName'], 'Studio project');
      expect(created.data()['projectDescription'], '');
      expect(created.data()['isUrgent'], isTrue);
      expect(
        ProjectModel.fromJson(created.data()).deadlineAt?.toUtc(),
        DateTime.utc(2026, 12, 5, 7, 30),
      );
      final tasksCollection = created.reference.collection('tasks');
      final originalTask = (await tasksCollection.get()).docs.single;
      await tasksCollection.doc('remove').set({
        ...task().toJson(),
        'title': 'Remove me',
        'departmentId': 'assembly',
      });

      unawaited(router.push<void>('/projects/${created.id}'));
      await tester.pumpAndSettle();
      expect(find.text('Urgent'), findsOneWidget);
      expect(find.text('Dec 5, 2026 · 1:00 PM'), findsOneWidget);
      Future<void> selectAction(String label) async {
        await tester.tap(find.byTooltip('Project actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await selectAction('Edit project');
      expect(find.byType(ProjectForm), findsOneWidget);
      expect(find.text('Department'), findsOneWidget);
      expect(find.text('Assembly'), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      await tester.enterText(find.byType(TextFormField).first, 'Studio update');
      await tester.enterText(
        find.byType(TextFormField).last,
        'New description',
      );
      final priority = find.widgetWithText(SwitchListTile, 'Urgent project');
      await tester.ensureVisible(priority);
      await tester.tap(priority);
      Future<void> moveDeadline(String current, int day) async {
        final field = find.text(current);
        await tester.ensureVisible(field);
        await tester.tap(field);
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.byType(DatePickerDialog)))
            .pop(DateTime(2026, 12, day));
        await tester.pumpAndSettle();
      }

      await moveDeadline('Dec 5, 2026', 4);
      expect(find.text('Ends after the project deadline'), findsNWidgets(2));
      expect(
        tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Save changes'),
            )
            .onPressed,
        isNull,
      );
      expect((await originalTask.reference.get()).data()?['title'], 'Task');
      await moveDeadline('Dec 4, 2026', 7);
      expect(find.text('Ends after the project deadline'), findsNothing);
      final changeDeadlineTime = find.text('5:00 PM');
      await tester.ensureVisible(changeDeadlineTime);
      await tester.tap(changeDeadlineTime);
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Set time'))).pop(11 * 60 + 45);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Task'));
      await tester.tap(find.text('Task'));
      await tester.pumpAndSettle();
      expect(find.byType(EditTaskPage), findsOneWidget);
      expect(
        find.text('Project deadline · Dec 7, 2026 · 11:45 AM'),
        findsOneWidget,
      );
      Navigator.of(tester.element(find.byType(EditTaskPage))).pop(
        TaskModel(
          id: originalTask.id,
          title: 'Updated task',
          startDate: DateTime(2026, 12, 7),
          endDate: DateTime(2026, 12, 7),
          assignedUserId: 'lead',
          assignedUserName: 'Assembly Lead',
        ),
      );
      await tester.pumpAndSettle();
      final addTask = find.text('Add Task');
      await tester.ensureVisible(addTask);
      await tester.tap(addTask);
      await tester.pumpAndSettle();
      expect(find.byType(AddTaskPage), findsOneWidget);
      Navigator.of(tester.element(find.byType(AddTaskPage))).pop(task());
      await tester.pumpAndSettle();
      final remove = find.descendant(
        of: find.widgetWithText(Card, 'Remove me'),
        matching: find.byTooltip('Remove task'),
      );
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(find.text('Undo task removal'), findsOneWidget);
      expect((await tasksCollection.get()).docs, hasLength(2));
      expect((await originalTask.reference.get()).data()?['title'], 'Task');
      final saveEdits = find.text('Save changes');
      await tester.ensureVisible(saveEdits);
      await tester.tap(saveEdits);
      await tester.pumpAndSettle();
      expect(find.text('Studio update'), findsOneWidget);
      expect(find.text('New description'), findsOneWidget);
      expect((await created.reference.get()).data()?['isUrgent'], isFalse);
      expect(
        ProjectModel.fromJson((await created.reference.get()).data()!)
            .deadlineAt
            ?.toUtc(),
        DateTime.utc(2026, 12, 7, 6, 15),
      );
      taskFeed.updates.add({
        created.id: await taskFeed.getTasksOnce(created.id),
      });
      await tester.pumpAndSettle();
      expect(find.text('Due · Dec 7, 2026 · 11:45 AM'), findsOneWidget);
      final savedTask = TaskModel.fromFirestore(
        (await tasksCollection.get()).docs.singleWhere(
          (doc) => doc.id == originalTask.id,
        ),
      );
      expect(savedTask.title, 'Updated task');
      expect(savedTask.assignedUserId, 'lead');
      expect(savedTask.startDate, DateTime(2026, 12, 7));
      expect(savedTask.endDate, savedTask.startDate);
      expect((await tasksCollection.doc('remove').get()).exists, isFalse);
      expect((await tasksCollection.get()).docs, hasLength(2));

      await selectAction('Edit project');
      final clearDeadline = find.text('Clear deadline');
      await tester.ensureVisible(clearDeadline);
      await tester.tap(clearDeadline);
      await tester.pumpAndSettle();
      await tester.ensureVisible(saveEdits);
      await tester.tap(saveEdits);
      await tester.pumpAndSettle();
      expect(
        (await created.reference.get()).data()!.containsKey('deadlineAt'),
        isFalse,
      );
      expect(find.text('Planned finish'), findsOneWidget);

      await selectAction('Mark as urgent');
      expect(find.text('Urgent'), findsOneWidget);
      expect((await created.reference.get()).data()?['isUrgent'], isTrue);
      await selectAction('Mark as normal');
      expect(find.text('Urgent'), findsNothing);
      expect((await created.reference.get()).data()?['isUrgent'], isFalse);

      await selectAction('Delete project');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect((await created.reference.get()).exists, isTrue);
      await selectAction('Delete project');
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect((await created.reference.get()).exists, isFalse);
      expect((await created.reference.collection('tasks').get()).docs, isEmpty);
      expect(find.text('Create Project'), findsOneWidget);
    }),
  );

  testWidgets('Workspace role labels wrap with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 240,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WorkspaceRoleRing(
                    role: WorkspaceRole.owner,
                    child: CircleAvatar(radius: 16),
                  ),
                  WorkspaceRoleRing(
                    role: WorkspaceRole.departmentHead,
                    child: CircleAvatar(radius: 16),
                  ),
                  WorkspaceRoleRing(
                    role: WorkspaceRole.member,
                    child: CircleAvatar(radius: 16),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byTooltip('Owner'), findsOneWidget);
    expect(find.byTooltip('Dept. Head'), findsOneWidget);
    expect(find.byTooltip('Member'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Avatar colors are unique even when user ID hashes collide', () {
    final colors = assignAvatarColors(['Aa', 'BB']);
    expect(colors.values.toSet(), hasLength(2));
    expect(assignAvatarColors(['BB', 'Aa']), colors);
  });

  testWidgets('Signup stores both names and uses the surname for the avatar', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    final auth = AuthService(auth: _RegistrationAuth(), firestore: db);
    await auth.createUserWithEmailAndPassword(
      email: 'user@example.com',
      password: 'secret',
      firstName: '  Mary Jane ',
      lastName: ' Perera ',
    );
    final profile = (await auth.getCurrentUserModel())!;
    expect(profile.firstName, 'Mary Jane');
    expect(profile.lastName, 'Perera');
    expect(profile.name, 'Mary Jane Perera');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomDrawer(user: profile, onSignOut: () {}),
        ),
      ),
    );
    expect(find.text('MP'), findsOneWidget);
  });

  testWidgets(
    'Home opens the selected task and links to personal Today',
    (tester) =>
        withClock(Clock.fixed(DateTime.utc(2026, 12, 8, 3, 30)), () async {
          await tester.binding.setSurfaceSize(const Size(360, 740));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final db = FakeFirebaseFirestore();
          final workspace = WorkspaceService(firestore: db);
          await workspace.ownership.set({'ownerUid': 'user-id'});
          await workspace.departments.doc('studio').set({'name': 'Studio'});
          await db.collection('users').doc('user-id').set(user().toJson());
          final ref = db.collection('projects').doc('p');
          await ref.set({
            ...project().toJson(),
            'departmentId': 'studio',
            'projectName': 'Design sprint',
            'isUrgent': true,
          });
          TaskModel plan(String title, {String status = 'Not Started'}) =>
              TaskModel(
                title: title,
                startDate: DateTime.utc(2026, 12, 8),
                endDate: DateTime.utc(2026, 12, 8),
                status: status,
                assignedUserId: 'user-id',
              );
          await ref.collection('tasks').doc('running').set({
            ...plan('Current layout', status: 'Ongoing').toJson(),
            'activeTimerUserId': 'user-id',
            'activeSessionId': 'session',
            'departmentId': 'studio',
          });
          await db.collection('taskTimeEntries').doc('session').set({
            'employeeId': 'user-id',
            'projectId': 'p',
            'taskId': 'running',
            'departmentId': 'studio',
            'startedAt': clock.now().subtract(
              const Duration(minutes: 24, seconds: 16),
            ),
            'endedAt': null,
          });
          await ref.collection('tasks').doc('target').set({
            ...plan('Review artwork').toJson(),
            'departmentId': 'studio',
          });
          await ref.collection('tasks').doc('complete').set({
            ...plan('Brief', status: 'Completed').toJson(),
            'departmentId': 'studio',
          });
          final authEvents = StreamController<User?>();
          final tasks = _Tasks(db);
          final session = HomeDataProvider(
            authChanges: authEvents.stream,
            workspace: workspace,
            projects: _Projects(db),
            tasks: tasks,
            users: _Users(db),
          );
          final router = createAppRouter(session, initialLocation: '/main');
          addTearDown(() async {
            router.dispose();
            session.dispose();
            await authEvents.close();
            await tasks.updates.close();
          });
          await tester.pumpWidget(
            ChangeNotifierProvider.value(
              value: session,
              child: MaterialApp.router(routerConfig: router),
            ),
          );
          authEvents.add(_User());
          await tester.pumpAndSettle();

          expect(find.text('Running task'), findsOneWidget);
          expect(find.text('Current layout'), findsOneWidget);
          expect(find.text('In progress · 24:16'), findsOneWidget);
          expect(find.text('1 due today'), findsOneWidget);
          expect(find.text('Next task: Review artwork'), findsOneWidget);
          expect(find.text('Due today · 5:00 PM'), findsOneWidget);
          expect(find.text('My tasks · 1 of 3 complete'), findsOneWidget);
          expect(find.text('Recent Projects'), findsNothing);
          await tester.tap(find.text('Current layout'));
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<ProjectDetailPage>(find.byType(ProjectDetailPage))
                .focusTaskId,
            'running',
          );
          expect(find.text('Pause Task'), findsOneWidget);
          await tester.tap(find.text('Close'));
          await tester.pumpAndSettle();
          router.pop();
          await tester.pumpAndSettle();
          final open = find.text('Open task');
          await tester.ensureVisible(open);
          await tester.tap(open);
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<ProjectDetailPage>(find.byType(ProjectDetailPage))
                .focusTaskId,
            'target',
          );
          final dialog = find.byType(AlertDialog);
          expect(
            find.descendant(of: dialog, matching: find.text('Review artwork')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: dialog, matching: find.text('Current layout')),
            findsNothing,
          );
          await tester.tap(find.text('Close'));
          await tester.pumpAndSettle();
          router.pop();
          await tester.pumpAndSettle();
          final see = find.text('See my tasks');
          await tester.ensureVisible(see);
          await tester.tap(see);
          await tester.pumpAndSettle();
          expect(router.routeInformationProvider.value.uri.path, '/today');
          expect(find.byType(DailyWorkProgress), findsOneWidget);
          await tester.tap(find.text('Team progress'));
          await tester.pumpAndSettle();
          expect(find.text('Departments'), findsOneWidget);
          await tester.pumpWidget(const SizedBox.shrink());
        }),
  );

  testWidgets('Home uses distinct personal, department, and owner layouts', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    final workspace = WorkspaceService(firestore: db);
    await workspace.ownership.set({'ownerUid': 'owner'});
    final studio = workspace.departments.doc('studio');
    await studio.set({'name': 'Studio'});
    await workspace.departments.doc('warehouse').set({'name': 'Warehouse'});
    await workspace.members.doc('user-id').set({'departmentId': 'studio'});
    await db.collection('users').doc('user-id').set({
      ...user().toJson(),
      'departmentId': 'studio',
    });
    for (final (name, department, day, activityDay, employee, status) in [
      ('Studio draft', 'studio', 1, 7, 'user-id', 'Not Started'),
      ('Studio delivered', 'studio', 6, 6, 'other', 'Completed'),
      ('Studio in progress', 'studio', 5, 5, 'other', 'Ongoing'),
      ('Studio oldest', 'studio', 4, 4, 'other', 'Not Started'),
      ('Warehouse job', 'warehouse', 8, 8, 'other', 'Not Started'),
    ]) {
      final ref = db.collection('projects').doc();
      await ref.set({
        ...project().toJson(),
        'projectName': name,
        'departmentId': department,
        'createdAt': DateTime.utc(2026, 12, 1),
        'updatedAt': DateTime.utc(2026, 12, day),
      });
      await ref.collection('tasks').doc('t').set({
        ...task(status: status).toJson(),
        'departmentId': department,
        'assignedUserId': employee,
        'lastUpdated': DateTime.utc(2026, 12, activityDay),
      });
    }
    final authEvents = StreamController<User?>();
    final session = HomeDataProvider(
      authChanges: authEvents.stream,
      workspace: workspace,
      projects: ProjectService(firestore: db),
      tasks: TaskService(firestore: db),
      users: UserService(firestore: db),
    );
    final router = createAppRouter(session, initialLocation: '/main');
    addTearDown(() async {
      router.dispose();
      session.dispose();
      await authEvents.close();
    });
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: session,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    authEvents.add(_User());
    await tester.pumpAndSettle();
    expect(find.text('My Work'), findsOneWidget);
    expect(find.text('Team overview'), findsNothing);
    expect(find.text('Team progress'), findsNothing);
    expect(find.text('Recent Projects'), findsOneWidget);
    expect(find.text('Studio draft'), findsOneWidget);
    expect(find.text('Studio delivered'), findsNothing);

    await studio.update({'headUid': 'user-id'});
    await tester.pumpAndSettle();
    expect(find.text('Studio'), findsOneWidget);
    expect(find.text('Team progress'), findsOneWidget);
    expect(find.text('Warehouse'), findsNothing);
    expect(find.text('Studio delivered'), findsOneWidget);
    expect(find.textContaining('Finished · Updated'), findsOneWidget);
    expect(find.text('Warehouse job'), findsNothing);
    expect(find.text('Studio oldest'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Studio draft')).dy,
      lessThan(tester.getTopLeft(find.text('Studio delivered')).dy),
    );
    await tester.tap(find.text('Team progress'));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.queryParameters['view'],
      'team',
    );

    await workspace.ownership.update({'ownerUid': 'user-id'});
    authEvents.add(null);
    await tester.pumpAndSettle();
    authEvents.add(_User());
    await tester.pumpAndSettle();
    expect(session.isOwner, isTrue);
    router.go('/main');
    await tester.pumpAndSettle();
    expect(find.text('Team overview'), findsOneWidget);
    expect(find.text('Departments'), findsOneWidget);
    expect(find.text('My Work'), findsNothing);
    expect(find.text('Recent Projects'), findsOneWidget);
    expect(find.text('Warehouse job'), findsOneWidget);
    expect(find.text('Studio in progress'), findsNothing);
    final warehouse = find.text('Warehouse');
    await tester.ensureVisible(warehouse);
    await tester.tap(warehouse);
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.queryParameters['department'],
      'warehouse',
    );
    expect(find.text('Warehouse'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Tabs and project routes share listeners and keep search state', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    final authEvents = StreamController<User?>();
    final projects = _Projects(db);
    final tasks = _Tasks(db);
    final users = _Users(db);
    final session = HomeDataProvider(
      authChanges: authEvents.stream,
      projects: projects,
      tasks: tasks,
      users: users,
    );
    final router = createAppRouter(session, initialLocation: '/projects/p');
    addTearDown(() async {
      router.dispose();
      session.dispose();
      await authEvents.close();
      await tasks.updates.close();
    });
    const longName = 'User with a very long first name and surname';
    await db.collection('users').doc('user-id').set({
      ...user().toJson(),
      'name': longName,
    });
    await db.collection('users').doc('other').set({
      ...user().toJson(),
      'name': 'Sadamali',
      'email': 'other@example.com',
    });
    final projectRef = db.collection('projects').doc('p');
    await projectRef.set(project().toJson());
    await projectRef.collection('tasks').doc('t').set({
      ...task().toJson(),
      'assignedUserId': 'user-id',
      'assignedUserName': longName,
    });

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: session,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    authEvents.add(null);
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/signin');
    expect(projects.subscriptions, 0);
    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    expect(find.text('First name'), findsOneWidget);
    expect(find.text('Last name'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Welcome back.'), findsOneWidget);
    authEvents.add(_User());
    await tester.pumpAndSettle();
    expect(find.text('Project'), findsOneWidget);
    expect(find.text('Created by you'), findsOneWidget);
    expect(find.byTooltip('Project actions'), findsNothing);

    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final size in const [
      Size(320, 568),
      Size(640, 360),
      Size(1024, 768),
    ]) {
      await tester.binding.setSurfaceSize(size);
      router.go('/main');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Dashboard at $size');
      router.go('/projects/p');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Project detail at $size');
      final cards = find.byType(Card);
      expect(cards, findsNWidgets(2));
      final header = tester.getRect(cards.first);
      final task = tester.getRect(cards.last);
      expect(task.left, header.left, reason: 'Left edge at $size');
      expect(task.right, header.right, reason: 'Right edge at $size');
    }
    await tester.binding.setSurfaceSize(const Size(320, 360));
    final detailContext = tester.element(find.text('Tasks'));
    unawaited(
      showDialog<UserModel>(
        context: detailContext,
        builder: (_) => const UserSelectionDialog(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Assign to User'), findsOneWidget);
    expect(
      tester.takeException(),
      isNull,
      reason: 'User picker on a short screen',
    );
    Navigator.of(tester.element(find.text('Assign to User'))).pop();
    await tester.pumpAndSettle();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    await tester.binding.setSurfaceSize(null);
    router.go('/main');
    await tester.pumpAndSettle();
    Future<void> selectTab(int index) async {
      tester
          .widget<NavigationBar>(find.byType(NavigationBar))
          .onDestinationSelected!(index);
      await tester.pumpAndSettle();
    }

    await selectTab(4);
    await tester.enterText(find.byType(TextField), 'Sada');
    await tester.pumpAndSettle();
    expect(find.text('Sadamali'), findsOneWidget);
    await selectTab(1);
    final allProjects = find.widgetWithText(ChoiceChip, 'All');
    expect(tester.widget<ChoiceChip>(allProjects).selected, isTrue);
    expect(router.routeInformationProvider.value.uri.path, '/projects');
    unawaited(router.push<void>('/projects/p'));
    await tester.pumpAndSettle();
    expect(find.text('Tasks'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(allProjects).selected, isTrue);
    await tester.tap(find.text('Finished'));
    await tester.pumpAndSettle();
    expect(find.text('No finished projects'), findsOneWidget);
    tasks.updates.add({
      'p': [task(status: 'Completed')],
    });
    await tester.pumpAndSettle();
    expect(find.text('Project'), findsOneWidget);
    await selectTab(4);
    expect(find.text('Sada'), findsOneWidget);
    expect(find.text('$longName (You)'), findsNothing);
    expect(
      [projects.subscriptions, tasks.subscriptions, users.subscriptions],
      [1, 1, 1],
    );

    authEvents.add(null);
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/signin');
    expect(session.users, isEmpty);
    expect(session.projects, isEmpty);
  });

  testWidgets('A saved profile photo URL is ignored in the account drawer', (
    tester,
  ) async {
    final legacyProfile = UserModel.fromJson({
      ...user().toJson(),
      'name': 'Nimal Perera',
      'profilePictureUrl': 'https://example.com/legacy-avatar.jpg',
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomDrawer(user: legacyProfile, onSignOut: () {}),
        ),
      ),
    );

    expect(find.text('NP'), findsOneWidget);
    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(avatar.backgroundImage, isNull);
  });

  test('Reopening a project can explicitly clear its old completion date', () {
    final finished = project().copyWith(
      isCompleted: true,
      completedDate: DateTime(2026),
    );
    expect(
      finished.copyWith(projectName: 'Renamed').completedDate,
      DateTime(2026),
    );
    expect(
      finished.copyWith(isCompleted: false, completedDate: null).completedDate,
      isNull,
    );
  });
  test(
    'Failed signup profile write rolls back the newly created auth session',
    () async {
      final auth = _RegistrationAuth();
      final db = FakeFirebaseFirestore(
        securityRules: 'service cloud.firestore { match /databases/{database}/documents { match /{document=**} { allow read, write: if false; } } }',
      );
      await expectLater(
        AuthService(auth: auth, firestore: db).createUserWithEmailAndPassword(
          email: 'user@example.com',
          password: 'secret',
          firstName: 'Test',
          lastName: 'User',
        ),
        throwsA(isA<AuthException>()),
      );
      expect(auth.account.deleted, true);
      expect(auth.signedOut, true);
    },
  );
  testWidgets('Login failure displays readable feedback and clears loading', (
    tester,
  ) async {
    final login = _DelayedLogin();
    await tester.pumpWidget(MaterialApp(home: SigninPage(authService: login)));
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'user@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pump();
    expect(find.text('Signing in…'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    login.result.completeError(
      const AuthException('Check your internet connection.'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Check your internet connection.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Deletion shows progress, prevents resubmission, and can retry', (
    tester,
  ) async {
    var operation = Completer<void>();
    var attempts = 0;
    bool? deleted;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => deleted = await confirmDeletion(
                context,
                title: 'Delete note?',
                description: 'Delete this note?',
                pendingMessage: 'Deleting note…',
                errorMessage: 'Could not delete the note. Try again.',
                onDelete: () {
                  attempts++;
                  return operation.future;
                },
              ),
              child: const Text('Open confirmation'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open confirmation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pump();
    expect(find.text('Deleting note…'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
    expect(attempts, 1);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Deleting note…'), findsOneWidget);
    expect(deleted, isNull);

    operation.completeError(StateError('Offline'));
    await tester.pumpAndSettle();
    expect(find.text('Could not delete the note. Try again.'), findsOneWidget);
    expect(find.text('Deleting note…'), findsNothing);
    operation = Completer<void>();
    await tester.tap(find.text('Delete'));
    await tester.pump();
    expect(attempts, 2);
    expect(find.text('Deleting note…'), findsOneWidget);
    operation.complete();
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
    expect(find.text('Delete note?'), findsNothing);
  });

  testWidgets('Successful login navigates to the main page', (tester) async {
    final login = _DelayedLogin();
    final router = GoRouter(
      initialLocation: '/signin',
      routes: [
        GoRoute(
          path: '/signin',
          builder: (_, __) => SigninPage(authService: login),
        ),
        GoRoute(
          path: '/main',
          builder: (_, __) => const Scaffold(body: Text('Dashboard')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'user@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pump();
    login.result.complete(_Credential());
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test('Email trims whitespace and rejects trailing malformed text', () {
    expect(validateEmail(' user@example.com '), isNull);
    expect(validateEmail('user@example.com extra'), isNotNull);
    expect(validateEmail('  '), isNotNull);
  });
  test('Sign-in trims email but preserves the exact password', () async {
    final auth = _Auth();
    await AuthService(auth: auth).signInWithEmailAndPassword(
      email: ' user@example.com ',
      password: ' secret ',
    );
    expect(auth.email, 'user@example.com');
    expect(auth.password, ' secret ');
  });
  for (final entry in {
    'network-request-failed': 'internet',
    'too-many-requests': 'wait',
    'invalid-credential': 'incorrect',
  }.entries) {
    test('Login reports ${entry.key} clearly', () async {
      final auth = _Auth()..errorCode = entry.key;
      await expectLater(
        AuthService(auth: auth).signInWithEmailAndPassword(
          email: 'user@example.com',
          password: 'secret',
        ),
        throwsA(predicate((e) => e.toString().contains(entry.value))),
      );
    });
  }
  test(
    'Existing account profile uses the document ID even when id is absent',
    () async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc('user-id').set({
        'name': 'Existing user',
      });
      final profile = await AuthService(
        auth: _Auth(),
        firestore: db,
      ).getCurrentUserModel();
      expect(profile!.id, 'user-id');
      expect(
        (await UserService(firestore: db).getAllUsers()).single.id,
        'user-id',
      );
    },
  );
  test(
    'Missing profile reports a recoverable error instead of returning null',
    () async {
      await expectLater(
        AuthService(
          auth: _Auth(),
          firestore: FakeFirebaseFirestore(),
        ).getCurrentUserModel(),
        throwsA(isA<StateError>()),
      );
    },
  );
  test('Models accept both local date maps and server timestamps', () {
    final original = task(
      status: 'Completed',
      actualEndDate: DateTime(2026, 12, 5),
    );
    final parsed = TaskModel.fromJson(original.toJson());
    expect(parsed.startDate, original.startDate);
    expect(parsed.actualEndDate, original.actualEndDate);
    final originalProject = project();
    expect(
      ProjectModel.fromJson(originalProject.toJson()).createdAt,
      originalProject.createdAt,
    );
    expect(UserModel.fromJson(user().toJson()).id, 'user-id');
    expect(NoteModel.fromMap({'createdAt': null}, 'note-id').id, 'note-id');
    expect(TaskModel.fromJson({'status': 'pending'}).status, 'Not Started');
  });
  test('Empty and partially completed projects have no completion date', () {
    expect(calculateProjectCompletionDate([]), isNull);
    expect(
      calculateProjectCompletionDate([
        task(),
        task(status: 'Completed', actualEndDate: DateTime(2026)),
      ]),
      isNull,
    );
  });
  test(
    'Create project writes initial tasks and completion state together',
    () async {
      final db = FakeFirebaseFirestore();
      final id = await ProjectService(firestore: db)
          .createProjectWithTasks(project(), user(), [task()]);
      expect(
        (await db.collection('projects').doc(id).get()).data()!['isCompleted'],
        false,
      );
      expect((await TaskService(firestore: db).getTasksOnce(id)).length, 1);
      await expectLater(
        ProjectService(firestore: db)
            .createProjectWithTasks(project(), user(), []),
        throwsArgumentError,
      );
      expect((await db.collection('projects').get()).docs.length, 1);
    },
  );
  test(
    'Project writes reject task plans beyond the effective deadline',
    () => withClock(Clock.fixed(DateTime.utc(2026, 12, 8)), () async {
      final db = FakeFirebaseFirestore();
      final projects = ProjectService(firestore: db);
      final tasks = TaskService(firestore: db);
      final earlierDeadline = DateTime.utc(2026, 12, 10, 6, 30);
      final laterDeadline = DateTime.utc(2026, 12, 12, 7, 30);
      TaskModel review(int day, {String? id}) => TaskModel(
        id: id,
        title: 'Review',
        startDate: taskDateFromCalendar(DateTime(2026, 12, day)),
        endDate: taskDateFromCalendar(DateTime(2026, 12, day)),
      );
      await expectLater(
        projects.createProjectWithTasks(
          project().copyWith(deadlineAt: earlierDeadline),
          user(),
          [review(12)],
        ),
        throwsStateError,
      );
      expect((await db.collection('projects').get()).docs, isEmpty);
      final id = await projects.createProjectWithTasks(
        project().copyWith(deadlineAt: laterDeadline),
        user(),
        [review(12)],
      );
      final original = await projects.getProjectById(id);
      final originalTasks = await tasks.getTasksOnce(id);
      final originalTask = originalTasks.single;
      Future<void> shorten(List<TaskModel> draft) => projects.saveProjectEdits(
        original: original,
        name: original.projectName,
        description: '',
        isUrgent: false,
        deadlineAt: earlierDeadline,
        originalTasks: originalTasks,
        tasks: draft,
        updateCompletion: true,
      );
      await expectLater(shorten(originalTasks), throwsStateError);
      expect(
        (await projects.getProjectById(id)).deadlineAt?.toUtc(),
        laterDeadline,
      );
      expect(
        taskCalendarDate((await tasks.getTasksOnce(id)).single.endDate),
        DateTime.utc(2026, 12, 12),
      );
      await shorten([review(10, id: originalTask.id)]);
      expect(
        (await projects.getProjectById(id)).deadlineAt?.toUtc(),
        earlierDeadline,
      );
      expect(
        taskDueAt(
          (await tasks.getTasksOnce(id)).single.endDate,
          earlierDeadline,
        ),
        earlierDeadline,
      );
      await expectLater(tasks.createTask(id, review(12)), throwsStateError);
      await expectLater(
        tasks.updateTask(id, originalTask.id!, review(12)),
        throwsStateError,
      );
      expect(await tasks.getTasksOnce(id), hasLength(1));
    }),
  );

  test(
    'Project writes preserve old deadlines and reject invalid replacements',
    () => withClock(Clock.fixed(DateTime.utc(2026, 12, 8)), () async {
      final db = FakeFirebaseFirestore();
      final projects = ProjectService(firestore: db);
      final oldDeadline = DateTime.utc(2026, 12, 7, 11, 30);
      final legacy = project().copyWith(deadlineAt: oldDeadline);
      await expectLater(
        projects.createProjectWithTasks(legacy, user(), [task()]),
        throwsStateError,
      );
      final ref = db.collection('projects').doc('legacy');
      await ref.set(legacy.toJson());
      final original = await projects.getProjectById(ref.id);
      Future<void> save(DateTime deadline) => projects.saveProjectEdits(
        original: original,
        name: 'Renamed project',
        description: '',
        isUrgent: false,
        deadlineAt: deadline,
        originalTasks: [],
        tasks: [],
        updateCompletion: false,
      );
      await expectLater(
        save(DateTime.utc(2026, 12, 8, 7, 15)),
        throwsStateError,
      );
      await save(oldDeadline);
      final saved = await projects.getProjectById(ref.id);
      expect(saved.projectName, 'Renamed project');
      expect(saved.deadlineAt?.toUtc(), oldDeadline);
    }),
  );

  test('Finished projects lock editing, deletion and task changes', () async {
    final db = FakeFirebaseFirestore();
    final projects = ProjectService(firestore: db);
    final tasks = TaskService(firestore: db);
    final id = await projects.createProjectWithTasks(project(), user(), [
      task(),
      task(),
    ]);
    final [first, second] = await tasks.getTasksOnce(id);
    final taskId = first.id!;
    Future<TaskModel> firstTask() async =>
        (await tasks.getTasksOnce(id)).firstWhere((task) => task.id == taskId);
    await tasks.completeTask(id, taskId);
    expect((await projects.getProjectById(id)).isCompleted, false);
    expect((await firstTask()).actualEndDate, isNotNull);
    await tasks.updateTaskStatus(
      projectId: id,
      taskId: taskId,
      status: 'Ongoing',
    );
    expect((await projects.getProjectById(id)).isCompleted, false);
    expect((await projects.getProjectById(id)).completedDate, isNull);
    expect((await firstTask()).actualEndDate, isNull);
    await tasks.completeTask(id, taskId);
    final addedId = await tasks.createTask(id, task());
    expect((await projects.getProjectById(id)).isCompleted, false);
    await tasks.deleteTask(id, addedId);
    await projects.updateProject(id, isUrgent: true);
    await expectLater(projects.deleteProjectWithTasks(id), throwsStateError);
    await tasks.completeTask(id, second.id!);
    final finished = await projects.getProjectById(id);
    expect(finished.isCompleted, isTrue);
    expect(finished.completedDate, isNotNull);
    await expectLater(
      projects.updateProject(id, isUrgent: false),
      throwsStateError,
    );
    await expectLater(projects.deleteProjectWithTasks(id), throwsStateError);
    await expectLater(tasks.createTask(id, task()), throwsStateError);
    await expectLater(tasks.deleteTask(id, taskId), throwsStateError);
    for (final updateProject in [true, false]) {
      await expectLater(
        tasks.updateTaskStatus(
          projectId: id,
          taskId: taskId,
          status: 'Ongoing',
          updateProject: updateProject,
        ),
        throwsStateError,
      );
    }
    // Employee completions can leave older parent metadata stale.
    await db.collection('projects').doc(id).update({'isCompleted': false});
    await expectLater(
      projects.saveProjectEdits(
        original: finished,
        name: 'Renamed',
        description: '',
        isUrgent: true,
        originalTasks: await tasks.getTasksOnce(id),
        tasks: await tasks.getTasksOnce(id),
        updateCompletion: true,
      ),
      throwsStateError,
    );
  });
  test('Deleting a project with over 500 tasks removes every task', () async {
    final db = FakeFirebaseFirestore();
    final ref = db.collection('projects').doc('large');
    await ref.set(project().toJson());
    for (var i = 0; i < 505; i++) {
      await ref.collection('tasks').doc('$i').set(task().toJson());
    }
    await ProjectService(firestore: db).deleteProjectWithTasks(ref.id);
    expect((await ref.get()).exists, false);
    expect((await ref.collection('tasks').get()).docs, isEmpty);
  });
  test(
    'Notes stay private to their owner and are sorted newest first',
    () async {
      final db = FakeFirebaseFirestore();
      final notes = NoteService(firestore: db);
      for (final day in [1, 3, 2]) {
        await notes.createNote(
          NoteModel(
            title: 'Note $day',
            content: 'Content',
            createdById: 'user-id',
            createdByName: 'User',
            createdAt: DateTime(2026, 12, day),
          ),
        );
      }
      await notes.createNote(
        NoteModel(
          title: 'Other',
          content: 'Content',
          createdById: 'other',
          createdByName: 'Other',
          createdAt: DateTime(2026, 12, 4),
        ),
      );
      expect(
        (await notes.getNotesByUser('user-id').first).map((n) => n.title),
        ['Note 3', 'Note 2', 'Note 1'],
      );
    },
  );
  testWidgets(
    'Login completion after leaving screen does not use disposed context',
    (tester) async {
      final login = _DelayedLogin();
      await tester.pumpWidget(
        MaterialApp(home: SigninPage(authService: login)),
      );
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'user@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), ' secret ');
      await tester.ensureVisible(find.text('Sign In'));
      await tester.tap(find.text('Sign In'));
      await tester.pump();
      expect(login.password, ' secret ');
      await tester.pumpWidget(const SizedBox());
      login.result.completeError(Exception('offline'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
  for (final lastDay in [10, 12, 16]) {
    testWidgets(
      lastDay == 10
          ? 'Add Task blocks days after the project deadline'
          : lastDay == 12
          ? 'Add Task saves a single day'
          : 'Add Task saves a date range',
      (tester) {
        final month = DateTime.now();
        final now = taskDateFromCalendar(DateTime(month.year, month.month, 8));
        return withClock(Clock.fixed(now), () async {
          TaskModel? result;
          DateTime workDate(int day) {
            final date = DateTime(month.year, month.month, day);
            return date.weekday == DateTime.sunday
                ? DateTime(month.year, month.month, day + 1)
                : date;
          }

          final start = workDate(lastDay == 10 ? 10 : 12);
          final end = workDate(lastDay);
          final deadline = lastDay == 10
              ? DateTime.utc(month.year, month.month, end.day, 6, 30)
              : null;
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: const [
                flutter.DefaultMaterialLocalizations.delegate,
              ],
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    child: const Text('New task'),
                    onPressed: () async {
                      result = await Navigator.push<TaskModel>(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              AddTaskPage(projectDeadline: deadline),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('New task'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Time Period'));
          await tester.pumpAndSettle();
          final firstDay = start.day;
          final endDay = end.day;
          await tester.tap(find.text('$firstDay'));
          if (lastDay == 10) {
            await tester.tap(
              find.text('${workDate(14).day}'),
              warnIfMissed: false,
            );
          } else if (lastDay == 12) {
            final sunday = start.day + DateTime.sunday - start.weekday;
            await tester.tap(find.text('3'), warnIfMissed: false);
            await tester.tap(find.text('$sunday'), warnIfMissed: false);
          } else {
            await tester.tap(find.text('$endDay'));
          }
          await tester.tap(find.text('OK'));
          await tester.pumpAndSettle();

          final suffix =
              '/${month.month.toString().padLeft(2, '0')}/${month.year}';
          expect(
            find.text(
              endDay == firstDay
                  ? '$firstDay$suffix'
                  : '$firstDay$suffix - $endDay$suffix',
            ),
            findsOneWidget,
          );
          await tester.enterText(find.byType(TextFormField), 'Prepare artwork');
          final save = find.widgetWithText(ElevatedButton, 'Add Task');
          await tester.ensureVisible(save);
          await tester.tap(save);
          await tester.pumpAndSettle();
          expect(
            taskCalendarDate(result!.startDate),
            DateTime.utc(month.year, month.month, firstDay),
          );
          expect(
            taskCalendarDate(result!.endDate),
            DateTime.utc(month.year, month.month, endDay),
          );
          if (deadline != null)
            expect(taskDueAt(result!.endDate, deadline), deadline);
        });
      },
    );
  }

  testWidgets(
    'Editing completed task preserves status and completion date',
    (tester) => withClock(Clock.fixed(DateTime.utc(2026, 12, 8)), () async {
      TaskModel? result;
      final original = task(
        id: 'completed-task',
        status: 'Completed',
        actualEndDate: DateTime(2026, 12, 5),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            flutter.DefaultMaterialLocalizations.delegate,
          ],
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                child: const Text('Edit'),
                onPressed: () async {
                  result = await Navigator.push<TaskModel>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EditTaskPage(task: original),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Time Period'));
      await tester.pumpAndSettle();
      expect(find.text('CANCEL'), findsOneWidget);
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();
      expect(find.text('01/12/2026 - 05/12/2026'), findsOneWidget);
      await tester.tap(find.text('Time Period'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('9'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('09/12/2026'), findsOneWidget);
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(result!.status, 'Completed');
      expect(result!.actualEndDate, original.actualEndDate);
      expect(taskCalendarDate(result!.startDate), DateTime.utc(2026, 12, 9));
      expect(result!.endDate, result!.startDate);
    }),
  );
}
