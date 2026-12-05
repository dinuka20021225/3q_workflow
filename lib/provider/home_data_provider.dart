import 'package:material_ui/material_ui.dart';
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

  HomeDataProvider() {
    loadData();
  }

  Future<void> loadData() async {
    loading = true;
    notifyListeners();

    try {
      user = await AuthService().getCurrentUserModel();
      final projects = (await ProjectService().getAllProjects())
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final tasks = await TaskService().getAllTasks();
      final users = await UserService().getAllUsers();

      completedTasks = tasks.where((t) => t.status == 'Completed').length;
      projectCount = projects.length;
      userCount = users.length;

      ongoingProjects = [];
      for (final project in projects) {
        final taskList =
            await TaskService().getTasksForProject(project.id!).first;
        if (taskList.isEmpty) continue;

        final completedCount =
            taskList.where((t) => t.status == 'Completed').length;
        if (completedCount / taskList.length < 1.0) {
          ongoingProjects.add({'project': project, 'tasks': taskList});
        }
      }
      error = null;
    } catch (e) {
      error = e.toString();
    }

    loading = false;
    notifyListeners();
  }
}
