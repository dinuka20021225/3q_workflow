import 'package:_3q_workflow/services/daily_work_service.dart';
import 'package:_3q_workflow/models/task_model.dart';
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
import 'package:_3q_workflow/widgets/workspace_role_ring.dart';
import 'package:_3q_workflow/provider/home_data_provider.dart';
import 'package:_3q_workflow/routers/router.dart';
import 'package:_3q_workflow/pages/auth_pages/signin_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/edit_task_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/add_task_page.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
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

TaskModel task({String status = 'Not Started', DateTime? actualEndDate}) =>
    TaskModel(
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
  testWidgets(
    'An unassigned account sees real directory entries until assigned',
    (tester) async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc('user-id').set(user().toJson());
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
    },
  );

  testWidgets('Owner picks task assignees from the project department', (
    tester,
  ) async {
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
    final session = HomeDataProvider(
      authChanges: auth.stream,
      workspace: workspace,
      projects: _Projects(db),
      users: _Users(db),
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
  });

  testWidgets('Member can plan, complete and submit work on a narrow screen', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.binding.setSurfaceSize(const Size(320, 568));
    final db = FakeFirebaseFirestore();
    final workspace = WorkspaceService(firestore: db);
    await workspace.departments.doc('assembly').set({'name': 'Assembly'});
    await workspace.members.doc('user-id').set({'departmentId': 'assembly'});
    await db.collection('users').doc('user-id').set({
      ...user().toJson(),
      'departmentId': 'assembly',
    });
    final auth = StreamController<User?>();
    final session = HomeDataProvider(
      authChanges: auth.stream,
      workspace: workspace,
      projects: ProjectService(firestore: db),
      users: UserService(firestore: db),
      tasks: TaskService(firestore: db),
    );
    final router = createAppRouter(session, initialLocation: '/today');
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
    expect(find.text('No plan yet'), findsOneWidget);

    for (final item in ['Draft update', 'Review notes']) {
      await tester.scrollUntilVisible(find.text('Add work'), 70);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add work'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), item);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
    }

    await tester.ensureVisible(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('50% · 1 of 2 done'), -100);
    await tester.pumpAndSettle();
    expect(find.text('50% · 1 of 2 done'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Submit Day'), 70);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Day'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Submit Day'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Submitted'), -100);
    await tester.pumpAndSettle();
    expect(find.text('Submitted'), findsOneWidget);
    expect(find.text('Add work'), findsNothing);
    expect(
      tester.widget<Checkbox>(find.byType(Checkbox).first).onChanged,
      isNull,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('Completing assigned tasks fills the draft without changing a submitted chart', () async {
    final db = FakeFirebaseFirestore();
    final daily = DailyWorkService(db);
    final service = TaskService(firestore: db);
    final day = DailyWork.dayKey(DailyWork.today(DateTime.now()));
    final tasks = db.collection('projects').doc('p').collection('tasks');
    for (final title in ['Review draft', 'Publish update']) {
      await tasks.doc(title).set({
        'title': title,
        'status': 'Not Started',
        'assignedUserId': 'employee',
        'departmentId': 'marketing',
      });
    }
    const label = 'Campaign · Review draft';
    await daily.change(
      day,
      'employee',
      'marketing',
      (_) => const DailyWork(items: [label]),
    );
    Future<void> complete(String title) => service.updateTaskStatus(
      projectId: 'p',
      taskId: title,
      status: 'Completed',
      updateProject: false,
      dailyWorkFor: (uid: 'employee', projectName: 'Campaign'),
    );
    await complete('Review draft');
    final chart = db
        .collection('dailyWork')
        .doc(day)
        .collection('entries')
        .doc('employee');
    final draft = DailyWork.fromMap((await chart.get()).data());
    expect(draft.items, [label]);
    expect(draft.done, {label});
    await daily.change(
      day,
      'employee',
      'marketing',
      (work) => DailyWork(items: work.items, done: work.done, submitted: true),
    );
    await complete('Publish update');
    final submitted = DailyWork.fromMap((await chart.get()).data());
    expect(submitted.items, [label]);
    expect(submitted.submitted, isTrue);
    expect(
      (await tasks.doc('Publish update').get()).data()!['status'],
      'Completed',
    );
  });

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
    expect(find.text('3Q Workflow'), findsOneWidget);
    authEvents.add(_User());
    await tester.pumpAndSettle();
    expect(find.text('Project'), findsOneWidget);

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
    expect(find.text('Ongoing Projects'), findsOneWidget);
    unawaited(router.push<void>('/projects/p'));
    await tester.pumpAndSettle();
    expect(find.text('Tasks'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Ongoing Projects'), findsOneWidget);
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
    login.result.completeError(
      const AuthException('Check your internet connection.'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Check your internet connection.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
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
  test('Completing, reopening, adding, deleting tasks keep project status consistent', () async {
    final db = FakeFirebaseFirestore();
    final projects = ProjectService(firestore: db);
    final tasks = TaskService(firestore: db);
    final id = await projects.createProjectWithTasks(project(), user(), [
      task(),
    ]);
    final taskId = (await tasks.getTasksOnce(id)).single.id!;
    await tasks.completeTask(id, taskId);
    expect((await projects.getProjectById(id)).isCompleted, true);
    expect((await tasks.getTasksOnce(id)).single.actualEndDate, isNotNull);
    await tasks.updateTaskStatus(
      projectId: id,
      taskId: taskId,
      status: 'Ongoing',
    );
    expect((await projects.getProjectById(id)).isCompleted, false);
    expect((await projects.getProjectById(id)).completedDate, isNull);
    expect((await tasks.getTasksOnce(id)).single.actualEndDate, isNull);
    await tasks.completeTask(id, taskId);
    final addedId = await tasks.createTask(id, task());
    expect((await projects.getProjectById(id)).isCompleted, false);
    await tasks.deleteTask(id, addedId);
    expect((await projects.getProjectById(id)).isCompleted, true);
    await tasks.deleteTask(id, taskId);
    expect((await projects.getProjectById(id)).isCompleted, false);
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
  testWidgets('Editing completed task preserves status and completion date', (
    tester,
  ) async {
    TaskModel? result;
    final original = task(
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
    await tester.tapAt(tester.getCenter(find.byType(TextFormField).first));
    await tester.pumpAndSettle();
    expect(find.text('CANCEL'), findsOneWidget);
    await tester.tap(find.text('CANCEL'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(result!.status, 'Completed');
    expect(result!.actualEndDate, original.actualEndDate);
  });
}
