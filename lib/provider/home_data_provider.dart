import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/project_service.dart';
import '../services/task_service.dart';
import '../services/user_service.dart';

class HomeDataProvider extends ChangeNotifier {
  UserModel? user;
  int projectCount = 0;
  int completedTasks = 0;
  int userCount = 0;
  List<Map<String, dynamic>> ongoingProjects = [];
  bool loading = true;
  String? error;
  int _generation = 0;
  bool _disposed = false;
  late final StreamSubscription<User?> _authSubscription;

  HomeDataProvider() {
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
      (_) => loadData(),
    );
  }

  Future<void> loadData() async {
    if (_disposed) return;
    final generation = ++_generation;
    user = null;
    projectCount = completedTasks = userCount = 0;
    ongoingProjects = [];
    error = null;
    if (FirebaseAuth.instance.currentUser == null) {
      loading = false;
      notifyListeners();
      return;
    }
    loading = true;
    notifyListeners();
    try {
      final nextUser = await AuthService().getCurrentUserModel();
      final projects = (await ProjectService().getAllProjects())
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final tasks = await TaskService().getAllTasks();
      final users = await UserService().getAllUsers();
      final nextProjects = <Map<String, dynamic>>[];
      for (final project in projects) {
        final list = await TaskService().getTasksOnce(project.id!);
        if (list.isEmpty || list.any((t) => t.status != 'Completed')) {
          nextProjects.add({'project': project, 'tasks': list});
        }
      }
      if (_disposed || generation != _generation) return;
      user = nextUser;
      completedTasks = tasks.where((t) => t.status == 'Completed').length;
      projectCount = projects.length;
      userCount = users.length;
      ongoingProjects = nextProjects;
    } catch (e) {
      if (_disposed || generation != _generation) return;
      error = e.toString();
    }
    if (_disposed || generation != _generation) return;
    loading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _authSubscription.cancel();
    super.dispose();
  }
}
