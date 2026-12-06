import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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
  }) : userId = null,
       day = null,
       departmentId = null;
  const TrackedWorkTime.day({
    super.key,
    required this.userId,
    required this.day,
    this.departmentId,
  }) : projectId = null,
       taskId = null,
       trackingStarted = false;
  const TrackedWorkTime.department({
    super.key,
    required this.departmentId,
    required this.day,
  }) : projectId = null,
       taskId = null,
       userId = null,
       trackingStarted = false;
  final String? projectId, taskId, userId, departmentId;
  final DateTime? day;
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
          (entry) => widget.day != null && widget.userId == null
              ? entry.departmentId == widget.departmentId &&
                    entry.employeeId != session.access?.ownerUid
              : widget.userId != null
              ? entry.employeeId == widget.userId &&
                    (widget.departmentId == null ||
                        entry.departmentId == widget.departmentId)
              : entry.projectId == widget.projectId &&
                    entry.taskId == widget.taskId,
        )
        .toList();
    if (widget.taskId != null && entries.isEmpty && !widget.trackingStarted)
      return const Text('Working time · Not tracked');
    final now = DateTime.now();
    final duration = entries.fold(
      Duration.zero,
      (sum, entry) => sum + entry.workingTime(day: widget.day, now: now),
    );
    final active = entries.any((entry) => entry.endedAt == null);
    final suffix = widget.day != null
        ? widget.userId == null
              ? ''
              : WorkSchedule.capacity(widget.day!) == Duration.zero
              ? ' · Non-working day'
              : ' · Scheduled ${WorkSchedule.format(WorkSchedule.capacity(widget.day!))}'
        : active
        ? WorkSchedule.isWorking(now)
              ? ' · Running'
              : ' · Outside working hours'
        : '';
    final timerState =
        widget.day != null &&
            widget.userId != null &&
            active &&
            WorkSchedule.date(WorkSchedule.local(now)) ==
                WorkSchedule.date(widget.day!)
        ? WorkSchedule.isWorking(now)
              ? ' · Running'
              : ' · Outside working hours'
        : '';
    return Text(
      'Working time · ${WorkSchedule.format(duration)}$suffix$timerState',
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}
