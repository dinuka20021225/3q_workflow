import 'package:material_ui/material_ui.dart';

import 'loading_status.dart';

Future<bool> confirmDeletion(
  BuildContext context, {
  required String title,
  required String description,
  required String pendingMessage,
  required String errorMessage,
  required Future<void> Function() onDelete,
}) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _DeletionDialog(
          title: title,
          description: description,
          pendingMessage: pendingMessage,
          errorMessage: errorMessage,
          onDelete: onDelete,
        ),
      ) ??
      false;
}

class _DeletionDialog extends StatefulWidget {
  const _DeletionDialog({
    required this.title,
    required this.description,
    required this.pendingMessage,
    required this.errorMessage,
    required this.onDelete,
  });

  final String title;
  final String description;
  final String pendingMessage;
  final String errorMessage;
  final Future<void> Function() onDelete;

  @override
  State<_DeletionDialog> createState() => _DeletionDialogState();
}

class _DeletionDialogState extends State<_DeletionDialog> {
  bool _deleting = false;
  bool _failed = false;

  Future<void> _delete() async {
    if (_deleting) return;
    setState(() {
      _deleting = true;
      _failed = false;
    });
    try {
      await widget.onDelete();
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _deleting = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_deleting,
    child: AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: Text(_failed ? widget.errorMessage : widget.description),
      actions: [
        TextButton(
          onPressed: _deleting ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _deleting ? null : _delete,
          child: _deleting
              ? LoadingStatus(widget.pendingMessage, compact: true)
              : const Text('Delete'),
        ),
      ],
    ),
  );
}
