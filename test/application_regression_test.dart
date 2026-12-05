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
import 'package:_3q_workflow/services/note_service.dart';
import 'package:_3q_workflow/widgets/helper_function.dart';
import 'package:_3q_workflow/pages/auth_pages/signin_page.dart';
import 'package:_3q_workflow/pages/navigation_pages/create_project_nested_pages/edit_task_page.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:async';

class _Credential extends Fake implements UserCredential {}

class _User extends Fake implements User {
  @override
  String get uid => 'user-id';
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
  profilePictureUrl: '',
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
          name: 'User',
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
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              child: const Text('Edit'),
              onPressed: () async {
                result = await Navigator.push<TaskModel>(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        EditTaskPage(task: original, projectId: 'draft'),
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
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(result!.status, 'Completed');
    expect(result!.actualEndDate, original.actualEndDate);
  });
}
