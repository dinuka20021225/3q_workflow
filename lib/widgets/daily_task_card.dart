import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/daily_task_activity.dart';
import '../models/work_schedule.dart';
import '../provider/home_data_provider.dart';
import '../services/task_service.dart';
import '../services/task_time_service.dart';

class DailyTaskCard extends StatefulWidget {
  const DailyTaskCard({
    super.key,
    required this.activity,
    required this.day,
    this.allowActions = false,
  });
  final DailyTaskActivity activity;
  final DateTime day;
  final bool allowActions;
  @override
  State<DailyTaskCard> createState() => _DailyTaskCardState();
}

class _DailyTaskCardState extends State<DailyTaskCard> {
  bool _busy = false;
  Future<void> _act(String action) async {
    final session = context.read<HomeDataProvider>();
    final item = widget.activity;
    final project = session.projects
        .where((p) => p.id == item.projectId)
        .firstOrNull;
    final task = session
        .tasksFor(item.projectId)
        .where((t) => t.id == item.taskId)
        .firstOrNull;
    if (_busy ||
        session.workspace == null ||
        project == null ||
        task == null ||
        task.assignedUserId != session.userId ||
        !session.canUpdateTask(project, task))
      return;
    setState(() => _busy = true);
    try {
      final db = session.workspace!.db;
      final timer = TaskTimeService(db);
      if (action == 'complete') {
        await TaskService(firestore: db).updateTaskStatus(
          projectId: item.projectId,
          taskId: item.taskId,
          status: 'Completed',
          updateProject: session.canManageProject(project),
        );
      } else if (action == 'pause') {
        await timer.pause(item.projectId, item.taskId);
      } else {
        await timer.start(item.projectId, item.taskId, session.userId!);
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StateError
                  ? error.message.toString()
                  : 'Could not update this task. Please try again.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.activity;
    final task = item.task;
    final session = context.watch<HomeDataProvider>();
    final canAct =
        widget.allowActions &&
        task != null &&
        task.status != 'Completed' &&
        task.assignedUserId == session.userId;
    final running =
        task?.activeTimerUserId == session.userId &&
        task?.activeSessionId != null;
    final today =
        WorkSchedule.date(widget.day) ==
        WorkSchedule.date(WorkSchedule.local(DateTime.now()));
    final status = item.completedToday
        ? today
              ? 'Completed today'
              : 'Completed on this day'
        : item.running && today
        ? 'In progress'
        : task?.status == 'Completed'
        ? 'Worked on this day · Now completed'
        : item.hasActivity
        ? 'Paused / worked on this day'
        : 'Available to start';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.projectName,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            Text(item.title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(status),
            Text(
              'Time on this day · ${WorkSchedule.format(item.time(widget.day, DateTime.now()))}',
            ),
            if (today &&
                item.running &&
                !WorkSchedule.isWorking(DateTime.now()))
              const Text('Outside working hours · Timer counting is suspended'),
            if (canAct) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _act(running ? 'pause' : 'start'),
                    icon: Icon(running ? Icons.pause : Icons.play_arrow),
                    label: Text(
                      running
                          ? 'Pause'
                          : task.timeTrackingStarted
                          ? 'Resume'
                          : 'Start',
                    ),
                  ),
                  if (task.status == 'Ongoing')
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _act('complete'),
                      icon: const Icon(Icons.check),
                      label: const Text('Complete'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
