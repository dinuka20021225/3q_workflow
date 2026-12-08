import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/daily_task_activity.dart';
import '../models/work_schedule.dart';
import '../provider/home_data_provider.dart';
import '../models/work_review.dart';
import '../routers/route_paths.dart';
import '../services/work_review_service.dart';
import '../services/task_time_service.dart';
import 'helper_function.dart';
import 'loading_status.dart';
import 'review_event_row.dart';

class DailyTaskCard extends StatefulWidget {
  const DailyTaskCard({
    super.key,
    required this.activity,
    required this.day,
    this.allowActions = false,
    this.showDue = false,
  });
  final DailyTaskActivity activity;
  final DateTime day;
  final bool allowActions;
  final bool showDue;
  @override
  State<DailyTaskCard> createState() => _DailyTaskCardState();
}

class _DailyTaskCardState extends State<DailyTaskCard> {
  String? _pendingMessage;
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
    if (_pendingMessage != null ||
        session.workspace == null ||
        project == null ||
        task == null ||
        task.assignedUserId != session.userId ||
        !session.canUpdateTask(project, task))
      return;
    setState(
      () => _pendingMessage = switch (action) {
        'submit' => 'Submitting for review…',
        'pause' => 'Pausing timer…',
        _ => task.timeTrackingStarted ? 'Resuming task…' : 'Starting task…',
      },
    );
    try {
      final db = session.workspace!.db;
      final timer = TaskTimeService(db);
      if (action == 'submit') {
        await WorkReviewService(db).apply(
          projectId: item.projectId,
          taskId: item.taskId,
          actorId: session.userId!,
          expectedEventId: task.reviewEventId,
          action: ReviewAction.submit,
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
      if (mounted) setState(() => _pendingMessage = null);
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
        task.canWork &&
        task.assignedUserId == session.userId;
    final running =
        task?.activeTimerUserId == session.userId &&
        task?.activeSessionId != null;
    final today =
        WorkSchedule.date(widget.day) ==
        WorkSchedule.date(WorkSchedule.local(DateTime.now()));
    final status =
        item.completedToday &&
            (!today || task == null || task.status == 'Completed')
        ? today
              ? 'Completed today'
              : 'Completed on this day'
        : today &&
              (task?.review?.pending == true ||
                  task?.review == ReviewState.changesRequested)
        ? task!.review!.label
        : item.running && today
        ? 'In progress'
        : task?.status == 'Completed'
        ? 'Worked on this day · Now completed'
        : item.hasActivity
        ? 'Paused / worked on this day'
        : widget.showDue && !widget.allowActions
        ? 'Scheduled'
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
            if (item.review?.hasActivityOnDay != true ||
                item.entries.isNotEmpty ||
                item.completedToday)
              Text(status),
            if (widget.showDue && task?.canWork == true && item.dueAt != null)
              Text('Due · ${formatProjectTimestamp(item.dueAt!)}'),
            if (item.entries.isNotEmpty || item.completedToday)
              Text(
                'Time on this day · ${WorkSchedule.format(item.time(widget.day, DateTime.now()))}',
              ),
            if (today &&
                item.running &&
                !WorkSchedule.isWorking(DateTime.now()))
              const Text('Outside working hours · Timer counting is suspended'),
            if (item.review case final review?)
              ExpansionTile(
                key: PageStorageKey((
                  item.projectId,
                  item.taskId,
                  widget.day,
                  'reviews',
                )),
                tilePadding: EdgeInsets.zero,
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: const Text('Review history'),
                subtitle: Text(
                  '${review.submissions} ${review.submissions == 1 ? 'submission' : 'submissions'}'
                  ' · ${review.changeRequests} ${review.changeRequests == 1 ? 'change request' : 'change requests'}',
                ),
                children: [
                  for (final (index, event)
                      in review.events.indexed.toList().reversed)
                    ReviewEventRow(
                      event: event,
                      label:
                          index > 0 && event.type == ReviewEventType.submitted
                          ? 'Resubmitted for review'
                          : null,
                    ),
                ],
              ),
            if (_pendingMessage case final message?) ...[
              const SizedBox(height: 12),
              LoadingStatus(message, compact: true),
            ] else if (canAct) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => _act(running ? 'pause' : 'start'),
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
                      onPressed: () => _act('submit'),
                      icon: const Icon(Icons.send_outlined),
                      label: Text(
                        task.review == ReviewState.changesRequested
                            ? 'Resubmit for review'
                            : 'Submit for review',
                      ),
                    ),
                ],
              ),
            ],
            if (today &&
                item.review == null &&
                GoRouter.maybeOf(context) != null &&
                task?.review != null &&
                task?.assignedUserId == session.userId &&
                _pendingMessage == null)
              TextButton(
                onPressed: () => context.push(
                  projectLocation(item.projectId, taskId: item.taskId),
                ),
                child: const Text('Review details'),
              ),
          ],
        ),
      ),
    );
  }
}
