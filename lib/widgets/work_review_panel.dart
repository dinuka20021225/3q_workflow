import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/project_model.dart';
import '../models/task_model.dart';
import '../models/work_review.dart';
import '../provider/home_data_provider.dart';
import '../services/work_review_service.dart';
import 'loading_status.dart';
import 'review_event_row.dart';

class WorkReviewPanel extends StatefulWidget {
  const WorkReviewPanel({
    super.key,
    required this.project,
    this.task,
    this.disabled = false,
  });

  final ProjectModel project;
  final TaskModel? task;
  final bool disabled;

  @override
  State<WorkReviewPanel> createState() => _WorkReviewPanelState();
}

class _WorkReviewPanelState extends State<WorkReviewPanel> {
  String? _pending;
  String? _error;
  bool _showHistory = false;
  Stream<List<ReviewEvent>>? _history;

  Future<void> _run(ReviewAction action) async {
    if (_pending != null || widget.disabled) return;
    final session = context.read<HomeDataProvider>();
    final project = widget.project;
    final task = widget.task;
    if (action == ReviewAction.submit
        ? !session.canSubmitReview(project, task)
        : !session.canReviewWork(project, task))
      return;
    final expectedEvent = task == null
        ? project.reviewEventId
        : task.reviewEventId;
    String? comment;
    if (action == ReviewAction.requestChanges) {
      comment = await showDialog<String>(
        context: context,
        builder: (_) => const _ChangesDialog(),
      );
      if (!mounted || comment == null || _pending != null) return;
    }
    setState(() {
      _error = null;
      _pending = switch (action) {
        ReviewAction.submit => 'Submitting for review…',
        ReviewAction.approve => 'Approving…',
        ReviewAction.requestChanges => 'Sending feedback…',
      };
    });
    try {
      await WorkReviewService(session.workspace!.db).apply(
        projectId: project.id!,
        taskId: task?.id,
        actorId: session.userId!,
        expectedEventId: expectedEvent,
        action: action,
        comment: comment,
      );
    } catch (error) {
      if (mounted)
        setState(
          () => _error = error is StateError
              ? error.message.toString()
              : 'Could not update the review. Try again.',
        );
    } finally {
      if (mounted) setState(() => _pending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    final project = widget.project;
    final task = widget.task;
    final state = task == null ? project.review : task.review;
    final canRead = session.canReadReview(project, task);
    final canSubmit = session.canSubmitReview(project, task);
    final canReview = session.canReviewWork(project, task);
    if (state == null && !canSubmit && _pending == null && _error == null) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final direct =
        canReview && session.isOwner && state == ReviewState.headPending;
    final showEvents = canRead && state != null;
    if (showEvents) {
      _history ??= WorkReviewService(session.workspace!.db)
          .history(project.id!, taskId: task?.id);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                state?.label ??
                    (task == null
                        ? 'Ready for project review'
                        : 'Submit completed work'),
                style: theme.textTheme.titleSmall,
              ),
              if (direct)
                const Text(
                  'The Department Head has not approved this task yet.',
                ),
              if (_error case final error?)
                Text(error, style: TextStyle(color: theme.colorScheme.error)),
              if (showEvents)
                StreamBuilder<List<ReviewEvent>>(
                  stream: _history,
                  builder: (context, snapshot) {
                    final events = snapshot.data ?? const <ReviewEvent>[];
                    final latest = events.firstOrNull;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!_showHistory &&
                            latest != null &&
                            (state == ReviewState.approved ||
                                state == ReviewState.changesRequested))
                          ReviewEventRow(event: latest),
                        if (_showHistory &&
                            snapshot.connectionState == ConnectionState.waiting)
                          const LoadingStatus(
                            'Loading review history…',
                            compact: true,
                          ),
                        if (_showHistory && snapshot.hasError)
                          TextButton(
                            onPressed: () => setState(
                              () => _history = WorkReviewService(
                                session.workspace!.db,
                              ).history(project.id!, taskId: task?.id),
                            ),
                            child: const Text('Retry loading review history'),
                          ),
                        if (_showHistory)
                          for (final event in events)
                            ReviewEventRow(event: event),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: () =>
                                setState(() => _showHistory = !_showHistory),
                            icon: const Icon(Icons.history_outlined),
                            label: Text(
                              _showHistory
                                  ? 'Hide review history'
                                  : 'Review history',
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              if (_pending case final message?)
                LoadingStatus(message, compact: true)
              else if (canSubmit || canReview) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (canSubmit)
                      FilledButton.tonal(
                        onPressed: widget.disabled
                            ? null
                            : () => _run(ReviewAction.submit),
                        child: Text(
                          state == ReviewState.changesRequested
                              ? 'Resubmit for review'
                              : 'Submit for review',
                        ),
                      ),
                    if (canReview) ...[
                      FilledButton(
                        onPressed: widget.disabled
                            ? null
                            : () => _run(ReviewAction.approve),
                        child: Text(direct ? 'Approve directly' : 'Approve'),
                      ),
                      OutlinedButton(
                        onPressed: widget.disabled
                            ? null
                            : () => _run(ReviewAction.requestChanges),
                        child: const Text('Request changes'),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ChangesDialog extends StatefulWidget {
  const _ChangesDialog();

  @override
  State<_ChangesDialog> createState() => _ChangesDialogState();
}

class _ChangesDialogState extends State<_ChangesDialog> {
  final _form = GlobalKey<FormState>();
  String _comment = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Request changes'),
    content: Form(
      key: _form,
      child: TextFormField(
        autofocus: true,
        minLines: 2,
        maxLines: 5,
        maxLength: 1000,
        decoration: const InputDecoration(labelText: 'What needs to change?'),
        onChanged: (value) => _comment = value,
        validator: (value) =>
            value == null || value.trim().isEmpty ? 'Enter a comment' : null,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate())
            Navigator.pop(context, _comment.trim());
        },
        child: const Text('Send feedback'),
      ),
    ],
  );
}
