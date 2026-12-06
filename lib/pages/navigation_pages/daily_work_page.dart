import '../../widgets/tracked_work_time.dart';

import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/daily_task_activity.dart';
import '../../models/work_schedule.dart';
import '../../widgets/daily_task_card.dart';
import '../../provider/home_data_provider.dart';
import 'team_progress_view.dart';

class DailyWorkPage extends StatelessWidget {
  const DailyWorkPage({super.key, this.team = false});
  final bool team;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    final workspace = session.workspace;
    final access = session.access;
    final uid = session.userId;
    final showTeam = team || session.isOwner;
    return Scaffold(
      appBar: AppBar(
        title: Text(showTeam ? 'Team progress' : 'Today’s Work'),
        actions: [
          if (!showTeam && session.departmentId != null)
            IconButton(
              onPressed: () => context.push('/team-today'),
              tooltip: 'Department activity',
              icon: const Icon(Icons.groups_outlined),
            ),
        ],
      ),
      body: workspace == null || uid == null || access == null
          ? Center(
              child: Text(
                session.accessError == null
                    ? 'Loading workspace…'
                    : 'Could not load workspace access.',
              ),
            )
          : session.isUnassigned
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Today’s Work becomes available once you join a department.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : showTeam
          ? const TeamProgressView()
          : _DailyContent(
              key: ValueKey((uid, access, showTeam)),
              uid: uid,
              departmentId: access.departmentId,
            ),
    );
  }
}

class _DailyContent extends StatefulWidget {
  const _DailyContent({
    super.key,
    required this.uid,
    required this.departmentId,
  });
  final String uid;
  final String? departmentId;
  @override
  State<_DailyContent> createState() => _DailyContentState();
}

class _DailyContentState extends State<_DailyContent> {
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
    final now = DateTime.now();
    final day = WorkSchedule.local(now);
    if (session.projectsError != null || session.timeError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Could not load today’s activity.'),
            TextButton(
              onPressed: () {
                session.retry();
                session.retryTime();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (session.projectsLoading || session.timeLoading)
      return const Center(child: CircularProgressIndicator());
    final items = dailyTaskActivities(
      projects: session.projects,
      tasksFor: session.tasksFor,
      entries: session.timeEntries,
      userId: widget.uid,
      departmentId: widget.departmentId,
      day: day,
      now: now,
      includeAvailable: true,
    );
    final activity = items.where((item) => item.hasActivity).toList();
    final available = items.where((item) => !item.hasActivity).toList();
    final completed = activity.where((item) => item.completedToday).length;
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Text(
                MaterialLocalizations.of(context).formatFullDate(day),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              Text(
                '$completed completed',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              TrackedWorkTime.day(userId: widget.uid, day: day),
              const SizedBox(height: 20),
              if (items.isEmpty) const Text('No tasks for today.'),
              if (activity.isNotEmpty) ...[
                Text(
                  'Today’s activity',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
              ],
              for (final item in activity)
                DailyTaskCard(
                  key: ValueKey((item.projectId, item.taskId)),
                  activity: item,
                  day: day,
                  allowActions: true,
                ),
              if (available.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  'Assigned tasks',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
              ],
              for (final item in available)
                DailyTaskCard(
                  key: ValueKey((item.projectId, item.taskId)),
                  activity: item,
                  day: day,
                  allowActions: true,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
