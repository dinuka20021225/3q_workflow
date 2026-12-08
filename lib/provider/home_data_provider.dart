import '../models/project_stage.dart';
import '../models/work_review.dart';
import '../models/task_time_entry.dart';
import '../models/task_completion.dart';
import '../services/task_completion_service.dart';
import '../services/task_time_service.dart';

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/project_model.dart';
import '../models/task_model.dart';
import '../models/user_model.dart';
import '../services/project_service.dart';
import '../services/task_service.dart';
import '../services/user_service.dart';
import '../services/workspace_service.dart';

class HomeDataProvider extends ChangeNotifier {
  HomeDataProvider({
    Stream<User?>? authChanges,
    ProjectService? projects,
    TaskService? tasks,
    UserService? users,
    this.workspace,
  }) : _projects = projects ?? ProjectService(),
       _tasks = tasks ?? TaskService(),
       _users = users ?? UserService() {
    _authSubscription = (authChanges ?? FirebaseAuth.instance.userChanges())
        .listen(_setSession);
  }

  final WorkspaceService? workspace;
  StreamSubscription<List<TaskTimeEntry>>? _timeSubscription;
  StreamSubscription<List<TaskCompletion>>? _completionSubscription;
  List<TaskTimeEntry> timeEntries = const [];
  List<TaskCompletion> taskCompletions = const [];
  bool timeLoading = false;
  Object? timeError;
  bool completionsLoading = false;
  Object? completionsError;
  ProjectStage stageFor(ProjectModel project) =>
      projectStage(project, tasksFor(project.id));
  StreamSubscription<WorkspaceAccess>? _accessSubscription;
  WorkspaceAccess? access;
  StreamSubscription<Map<String, DepartmentLabel>>? _departmentSubscription;
  Map<String, DepartmentLabel> _departmentLabels = {};
  Object? accessError;
  Object? departmentsError;
  bool departmentsLoading = true;
  Map<String, DepartmentLabel> get departmentLabels =>
      Map.unmodifiable(_departmentLabels);
  bool get isOwner => access?.owner ?? false;
  String? get departmentId => access?.departmentId;
  final ProjectService _projects;
  final TaskService _tasks;
  final UserService _users;
  final _session = ValueNotifier<({bool ready, User? user})>((
    ready: false,
    user: null,
  ));
  late final StreamSubscription<User?> _authSubscription;
  StreamSubscription<List<ProjectModel>>? _projectSubscription;
  StreamSubscription<Map<String, List<TaskModel>>>? _taskSubscription;
  StreamSubscription<List<UserModel>>? _userSubscription;
  StreamSubscription<List<UserModel>>? _directorySubscription;
  StreamSubscription<UserModel?>? _ownerDirectorySubscription;
  UserModel? _publicOwner;
  bool _ownerDirectoryChecked = false;
  List<UserModel>? _directoryData;
  Object? _directoryError;
  int _generation = 0;

  List<ProjectModel>? _projectData;
  Map<String, List<TaskModel>>? _taskData;
  Map<String, UserModel>? _userData;
  Map<String, int> _avatarColors = {};
  String? _emailSyncAttempt;
  Object? _projectError;
  Object? _taskError;
  Object? _userError;

  Listenable get sessionChanges => _session;
  bool get authReady => _session.value.ready;
  String? get userId => _session.value.user?.uid;
  String? get email => _session.value.user?.email;
  UserModel? get user => userById(userId);
  bool get isAdmin => workspace == null
      ? (user?.isAdmin ?? false)
      : isOwner || (access?.head ?? false);

  bool canManageProject(ProjectModel project) => workspace == null
      ? isAdmin
      : isOwner ||
            (access?.head == true &&
                departmentId != null &&
                project.departmentId == departmentId);

  bool canChangeProject(ProjectModel project) =>
      canManageProject(project) ||
      (userId != null &&
          userId == project.createdById &&
          departmentId != null &&
          departmentId == project.departmentId);

  bool canEditProject(ProjectModel project) =>
      !projectsLoading &&
      projectsError == null &&
      canChangeProject(project) &&
      stageFor(project) != ProjectStage.finished &&
      project.review?.pending != true;

  bool canDeleteProject(ProjectModel project) =>
      !projectsLoading &&
      projectsError == null &&
      canChangeProject(project) &&
      stageFor(project) == ProjectStage.notStarted;

  bool canUpdateTask(ProjectModel project, TaskModel task) =>
      userId != null &&
      !isUnassigned &&
      stageFor(project) != ProjectStage.finished &&
      project.review?.pending != true &&
      task.review?.pending != true &&
      task.review != ReviewState.approved &&
      (canManageProject(project) ||
          (task.assignedUserId == userId &&
              (workspace == null ||
                  (departmentId != null &&
                      project.departmentId == departmentId))));

  bool ownsReviewWork(ProjectModel project, [TaskModel? task]) =>
      userId != null &&
      (task == null ? project.createdById : task.assignedUserId) == userId;

  bool canReadReview(ProjectModel project, [TaskModel? task]) =>
      workspace != null &&
      (canManageProject(project) || ownsReviewWork(project, task));

  bool canReviewWork(ProjectModel project, [TaskModel? task]) {
    if (!canReadReview(project, task)) return false;
    final state = task == null ? project.review : task.review;
    return isOwner
        ? state == ReviewState.ownerPending ||
              (task != null && state == ReviewState.headPending)
        : canManageProject(project) &&
              !ownsReviewWork(project, task) &&
              state == ReviewState.headPending;
  }

  bool canSubmitReview(ProjectModel project, [TaskModel? task]) {
    if (workspace == null ||
        isUnassigned ||
        stageFor(project) == ProjectStage.finished ||
        (!ownsReviewWork(project, task) && !(task == null && isOwner)))
      return false;
    final state = task == null ? project.review : task.review;
    if (state != null && state != ReviewState.changesRequested) return false;
    return task != null
        ? task.status == 'Ongoing' && project.review?.pending != true
        : isCompleted(project);
  }

  bool get isUnassigned =>
      workspace != null && access != null && !isOwner && departmentId == null;

  List<ProjectModel> get projects => _projectData ?? const [];
  Iterable<UserModel> get users => isUnassigned
      ? (_directoryData ?? const [])
      : (_userData?.values ?? const []);
  Iterable<UserModel> get people sync* {
    yield* users;
    final ownerId = access?.ownerUid;
    if (ownerId != null && !users.any((user) => user.id == ownerId)) {
      yield _publicOwner ??
          UserModel.fromJson({'id': ownerId, 'name': 'Workspace owner'});
    }
  }

  bool get usersLoading => isUnassigned
      ? _directoryData == null && _directoryError == null
      : _userData == null && _userError == null;
  bool get projectsLoading =>
      !isUnassigned &&
      (_projectData == null || _taskData == null) &&
      projectsError == null;
  Object? get projectsError => _projectError ?? _taskError;
  Object? get usersError => isUnassigned ? _directoryError : _userError;
  Object? get profileError =>
      _userError ??
      (_userData != null && user == null
          ? 'Your account profile is missing.'
          : null);

  UserModel? userById(String? id) =>
      _userData?[id] ?? (id == _publicOwner?.id ? _publicOwner : null);
  int? avatarColor(String? id) => _avatarColors[id];
  List<TaskModel> tasksFor(String? projectId) =>
      _taskData?[projectId] ?? const [];
  int get completedTasks => (_taskData?.values ?? const <List<TaskModel>>[])
      .expand((tasks) => tasks)
      .where((task) => task.status == 'Completed')
      .length;
  String? departmentNameFor(UserModel user) =>
      _departmentLabels[user.departmentId]?.name;

  WorkspaceRole roleFor(UserModel user) {
    if (access?.ownerUid == user.id) return WorkspaceRole.owner;
    if (user.departmentId == null) return WorkspaceRole.unassigned;
    if (_departmentLabels[user.departmentId]?.headUid == user.id ||
        (access?.head == true && userId == user.id))
      return WorkspaceRole.departmentHead;
    return WorkspaceRole.member;
  }

  bool isCompleted(ProjectModel project) {
    final tasks = tasksFor(project.id);
    return tasks.isNotEmpty &&
        tasks.every((task) => task.status == 'Completed');
  }

  bool hasTaskForCurrentUser(ProjectModel project) =>
      userId != null &&
      tasksFor(project.id).any((task) => task.assignedUserId == userId);

  void _setSession(User? user, {bool force = false}) {
    if (!force && authReady && user?.uid == userId && user?.email == email)
      return;
    access = null;
    accessError = null;
    _accessSubscription?.cancel();
    _projectData = null;
    _taskData = null;
    _userData = null;
    _avatarColors = {};
    _emailSyncAttempt = null;
    _projectError = _taskError = _userError = null;
    _session.value = (ready: true, user: user);
    _cancelSubscriptions();
    if (user != null && workspace == null) {
      _watchProjects();
      _watchTasks();
      _watchUsers();
    } else if (user != null) {
      _accessSubscription = workspace!
          .watch(user.uid)
          .distinct()
          .listen(
            (next) {
              if (userId != user.uid) return;
              _cancelSubscriptions();
              access = next;
              accessError = null;
              _projectData = null;
              _taskData = null;
              _userData = null;
              _avatarColors = {};
              _projectError = _taskError = _userError = null;
              _watchUsers();
              if (next.owner || next.departmentId != null) {
                _watchProjects();
                _watchTasks();
                _watchDepartmentLabels(next);
                _watchTime(next);
                _watchCompletions(next);
              }
              if (isUnassigned) {
                _watchDirectory();
              } else if (!next.owner && next.ownerUid != null) {
                _watchOwnerDirectory(next.ownerUid!);
              }
              notifyListeners();
            },
            onError: (Object error) {
              if (userId != user.uid) return;
              _cancelSubscriptions();
              access = null;
              accessError = error;
              _projectData = null;
              _taskData = null;
              _userData = null;
              _avatarColors = {};
              _projectError = _taskError = _userError = null;
              _watchUsers();
              notifyListeners();
            },
          );
    }
    notifyListeners();
  }

  void _watchDepartmentLabels(WorkspaceAccess next) {
    _departmentSubscription?.cancel();
    departmentsLoading = true;
    departmentsError = null;
    _departmentSubscription = _listen(
      workspace!.watchDepartmentLabels(next),
      (labels) {
        _departmentLabels = labels;
        departmentsLoading = false;
        departmentsError = null;
      },
      (error) {
        departmentsLoading = false;
        departmentsError = error;
      },
    );
  }

  void retryDepartments() {
    if (workspace == null || access == null || departmentsError == null) return;
    _watchDepartmentLabels(access!);
    notifyListeners();
  }

  void _watchTime(WorkspaceAccess next) {
    _timeSubscription?.cancel();
    timeLoading = true;
    timeError = null;
    _timeSubscription = _listen(
      TaskTimeService(workspace!.db).watch(
        departmentId: next.owner ? null : next.departmentId,
        employeeId: next.owner || next.head ? null : userId,
      ),
      (entries) {
        timeEntries = entries;
        timeLoading = false;
        timeError = null;
      },
      (error) {
        timeError = error;
        timeLoading = false;
      },
    );
  }

  void retryTime() {
    if (workspace == null || access == null || timeError == null) return;
    _watchTime(access!);
    notifyListeners();
  }

  void _watchCompletions(WorkspaceAccess next) {
    _completionSubscription?.cancel();
    completionsLoading = true;
    completionsError = null;
    _completionSubscription = _listen(
      TaskCompletionService(workspace!.db).watch(
        departmentId: next.owner ? null : next.departmentId,
        employeeId: next.owner || next.head ? null : userId,
      ),
      (records) {
        taskCompletions = records;
        completionsLoading = false;
        completionsError = null;
      },
      (error) {
        completionsLoading = false;
        completionsError = error;
      },
    );
  }

  void retryCompletions() {
    if (workspace == null || access == null || completionsError == null) return;
    _watchCompletions(access!);
    notifyListeners();
  }

  void retry() {
    if (accessError != null && userId != null) {
      _setSession(_session.value.user, force: true);
      return;
    }
    if (userId == null ||
        (projectsError == null && profileError == null && usersError == null))
      return;
    if (_projectError != null) _watchProjects();
    if (_taskError != null) _watchTasks();
    if (profileError != null) _watchUsers();
    if (isUnassigned && _directoryError != null) _watchDirectory();
    notifyListeners();
  }

  void _cancelSubscriptions() {
    _generation++;
    _projectSubscription?.cancel();
    _taskSubscription?.cancel();
    _userSubscription?.cancel();
    _projectSubscription = null;
    _taskSubscription = null;
    _userSubscription = null;
    _departmentSubscription?.cancel();
    _departmentSubscription = null;
    _departmentLabels = {};
    _timeSubscription?.cancel();
    _timeSubscription = null;
    _completionSubscription?.cancel();
    _completionSubscription = null;
    timeEntries = const [];
    taskCompletions = const [];
    timeLoading = false;
    timeError = null;
    completionsLoading = false;
    completionsError = null;
    departmentsLoading = true;
    departmentsError = null;
    _directorySubscription?.cancel();
    _directorySubscription = null;
    _directoryData = null;
    _directoryError = null;
    _ownerDirectorySubscription?.cancel();
    _ownerDirectorySubscription = null;
    _publicOwner = null;
    _ownerDirectoryChecked = false;
  }

  StreamSubscription<T> _listen<T>(
    Stream<T> stream,
    void Function(T) onData,
    void Function(Object) onError,
  ) {
    final generation = _generation;

    void apply(void Function() update) {
      if (generation != _generation) return;
      update();
      notifyListeners();
    }

    return stream.listen(
      (data) => apply(() => onData(data)),
      onError: (Object error) => apply(() => onError(error)),
    );
  }

  void _watchProjects() {
    _projectSubscription?.cancel();
    _projectError = null;
    _projectSubscription = _listen(
      workspace != null && !isOwner
          ? _projects.getDepartmentProjects(departmentId!)
          : _projects.getProjectsStream(),
      (items) {
        _projectError = null;
        _projectData = List.unmodifiable(
          items.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
        );
      },
      (error) => _projectError = error,
    );
  }

  void _watchTasks() {
    _taskSubscription?.cancel();
    _taskError = null;
    _taskSubscription = _listen(
      workspace != null && !isOwner
          ? _tasks.getTasksByProjectStreamForDepartment(departmentId!)
          : _tasks.getTasksByProjectStream(),
      (items) {
        _taskError = null;
        _taskData = items;
      },
      (error) => _taskError = error,
    );
  }

  void _watchDirectory() {
    _directorySubscription?.cancel();
    _directoryError = null;
    _directorySubscription = _listen(_users.watchDirectory(), (items) {
      _directoryData = items;
      _directoryError = null;
      _avatarColors = assignAvatarColors(items.map((item) => item.id));
    }, (error) => _directoryError = error);
  }

  void _watchOwnerDirectory(String uid) {
    _ownerDirectorySubscription = _listen(
      _users.watchDirectoryProfile(uid),
      (owner) => _publicOwner = owner,
      (_) => _publicOwner = null,
    );
  }

  void _watchUsers() {
    _userSubscription?.cancel();
    if (user == null) _userData = null;
    _userError = null;
    final stream = workspace != null && !isOwner
        ? (departmentId == null
              ? _users.watchOwnProfile(userId!)
              : _users.getDepartmentUsersStream(departmentId!))
        : _users.getUsersStream();
    _userSubscription = _listen(stream, (items) {
      _userError = null;
      _userData = {for (final user in items) user.id: user};
      if (!isUnassigned) _avatarColors = assignAvatarColors(_userData!.keys);
      final authUser = _session.value.user;
      final profile = user;
      final verifiedEmail = authUser?.email;
      if (isOwner &&
          !_ownerDirectoryChecked &&
          profile != null &&
          profile.name.trim().isNotEmpty) {
        _ownerDirectoryChecked = true;
        unawaited(
          _users.ensureDirectoryEntry(profile).catchError((Object _) {}),
        );
      }
      if (workspace != null &&
          profile != null &&
          verifiedEmail != null &&
          authUser!.emailVerified &&
          profile.email != verifiedEmail &&
          _emailSyncAttempt != verifiedEmail) {
        _emailSyncAttempt = verifiedEmail;
        unawaited(
          _users
              .syncVerifiedEmail(profile.id, verifiedEmail)
              .catchError((Object _) {}),
        );
      }
    }, (error) => _userError = error);
  }

  @override
  void dispose() {
    _cancelSubscriptions();
    _authSubscription.cancel();
    _accessSubscription?.cancel();
    _session.dispose();
    super.dispose();
  }
}

Map<String, int> assignAvatarColors(Iterable<String> userIds) {
  const rgbMask = 0xffffff;
  final ids = userIds.toSet().toList()..sort();
  final used = <int>{};
  return {for (final id in ids) id: _claimAvatarColor(id, used, rgbMask)};
}

int _claimAvatarColor(String id, Set<int> used, int rgbMask) {
  var color = 0x811c9d;
  for (final unit in id.codeUnits) {
    color = (color * 31 + unit) & rgbMask;
  }
  while (!used.add(color)) {
    color = (color + 0x9e3779) & rgbMask;
  }
  return 0xff000000 | color;
}
