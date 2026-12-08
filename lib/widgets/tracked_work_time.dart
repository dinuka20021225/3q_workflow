import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/task_time_entry.dart';
import '../models/work_schedule.dart';
import '../provider/home_data_provider.dart';

/// Live labels use persisted server timestamps; only the current active segment
/// uses the local clock until its final server timestamp arrives.
class TrackedWorkTime extends StatefulWidget {
  const TrackedWorkTime.task({
    super.key,
    required this.projectId,
    required this.taskId,
    this.trackingStarted = false,
  });
  final String projectId, taskId;
  final bool trackingStarted;
  @override
  State<TrackedWorkTime> createState() => _TrackedWorkTimeState();
}

class _TrackedWorkTimeState extends State<TrackedWorkTime> {
  Timer? _tick;
  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    if (session.workspace == null) return const SizedBox.shrink();
    if (session.timeError != null)
      return Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('Working time unavailable'),
          TextButton(onPressed: session.retryTime, child: const Text('Retry')),
        ],
      );
    if (session.timeLoading) return const Text('Loading working time…');
    final entries = session.timeEntries
        .where(
          (entry) =>
              entry.projectId == widget.projectId &&
              entry.taskId == widget.taskId,
        )
        .toList();
    final task = session
        .tasksFor(widget.projectId)
        .where((task) => task.id == widget.taskId)
        .firstOrNull;
    if (!session.isAdmin &&
        entries.isEmpty &&
        task?.assignedUserId != session.userId)
      return const SizedBox.shrink();
    if (entries.isEmpty && !widget.trackingStarted)
      return const Text('Working time · Not tracked');
    final now = DateTime.now();
    final duration = TaskTimeEntry.totalWorkingTime(entries, now: now);
    final active = entries.any((entry) => entry.endedAt == null);
    final suffix = active
        ? WorkSchedule.isWorking(now)
              ? ' · Running'
              : ' · Outside working hours'
        : '';
    return Text(
      'Working time · ${WorkSchedule.format(duration)}$suffix',
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}
