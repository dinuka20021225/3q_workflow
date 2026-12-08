import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/project_model.dart';
import '../../models/task_model.dart';
import '../../models/work_review.dart';
import '../../provider/home_data_provider.dart';
import '../../routers/route_paths.dart';
import '../../widgets/loading_status.dart';

typedef _ReviewItem = ({ProjectModel project, TaskModel? task});

List<_ReviewItem> _reviewItems(HomeDataProvider session) {
  bool visible(ProjectModel project, TaskModel? task, ReviewState? state) =>
      state != null &&
          state != ReviewState.approved &&
          session.canReadReview(project, task) ||
      task == null && session.canSubmitReview(project);

  return [
    for (final project in session.projects.where(
      (project) => project.id != null,
    )) ...[
      if (visible(project, null, project.review))
        (project: project, task: null),
      for (final task
          in session.tasksFor(project.id).where((task) => task.id != null))
        if (visible(project, task, task.review)) (project: project, task: task),
    ],
  ];
}

class ReviewQueueLink extends StatelessWidget {
  const ReviewQueueLink({super.key, required this.session});

  final HomeDataProvider session;

  @override
  Widget build(BuildContext context) {
    final items = _reviewItems(session);
    final manager = session.isOwner || session.access?.head == true;
    final count = items
        .where((item) => session.canReviewWork(item.project, item.task))
        .length;
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: colors.secondaryContainer,
      child: ListTile(
        textColor: colors.onSecondaryContainer,
        iconColor: colors.onSecondaryContainer,
        leading: Icon(
          Icons.fact_check_outlined,
          color: colors.onSecondaryContainer,
        ),
        title: Text(manager ? 'Reviews' : 'My submissions'),
        subtitle: Text(
          manager
              ? count == 0
                    ? 'No items need your approval'
                    : '$count waiting for your approval'
              : items.isEmpty
              ? 'Track submitted work'
              : '${items.length} active submissions',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/reviews'),
      ),
    );
  }
}

class ReviewsPage extends StatelessWidget {
  const ReviewsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    final manager = session.isOwner || session.access?.head == true;
    final items = _reviewItems(session);
    final needsReview = items
        .where((item) => session.canReviewWork(item.project, item.task))
        .toList();
    final toSubmit = items
        .where((item) => session.canSubmitReview(item.project, item.task))
        .toList();
    final waiting = items
        .where(
          (item) => !needsReview.contains(item) && !toSubmit.contains(item),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(manager ? 'Review queue' : 'My submissions'),
        leading: context.canPop()
            ? null
            : BackButton(onPressed: () => context.go('/main')),
      ),
      body: SafeArea(
        child: session.accessError != null || session.projectsError != null
            ? Center(
                child: TextButton(
                  onPressed: session.retry,
                  child: const Text('Retry loading reviews'),
                ),
              )
            : session.projectsLoading
            ? const LoadingStatus('Loading reviews…')
            : session.isUnassigned
            ? const Center(
                child: Text(
                  'Reviews are available after you join a department.',
                ),
              )
            : items.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    manager
                        ? 'No work is waiting for review.'
                        : 'Submitted tasks and projects will appear here.',
                  ),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      for (final (title, group) in [
                        ('Needs your review', needsReview),
                        ('Ready for you to submit', toSubmit),
                        (
                          manager ? 'Other review activity' : 'Awaiting review',
                          waiting,
                        ),
                      ])
                        if (group.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
                            child: Text(
                              title,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          for (final item in group)
                            _ReviewCard(item: item, session: session),
                          const SizedBox(height: 12),
                        ],
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.item, required this.session});

  final _ReviewItem item;
  final HomeDataProvider session;

  @override
  Widget build(BuildContext context) {
    final (:project, :task) = item;
    final state = task == null ? project.review : task.review;
    final department = session.departmentLabels[project.departmentId]?.name;
    final person = task?.assignedUserName ?? project.createdByName;
    final subtitle = [
      if (task != null) project.projectName,
      if (session.isOwner && department != null) department,
      if (person.isNotEmpty) person,
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          task == null ? Icons.folder_outlined : Icons.task_alt_outlined,
        ),
        title: Text(task?.title ?? project.projectName),
        subtitle: Text(
          [
            if (subtitle.isNotEmpty) subtitle,
            state?.label ?? 'All tasks approved',
            if (session.isOwner &&
                task != null &&
                state == ReviewState.headPending)
              'Direct approval available',
          ].join('\n'),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () =>
            context.push(projectLocation(project.id!, taskId: task?.id)),
      ),
    );
  }
}
