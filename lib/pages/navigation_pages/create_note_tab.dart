import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../models/note_model.dart';
import '../../models/user_model.dart';
import '../../services/note_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/custom_text_field.dart';

class CreateNoteTab extends StatefulWidget {
  const CreateNoteTab({super.key});
  @override
  State<CreateNoteTab> createState() => _CreateNoteTabState();
}

class _CreateNoteTabState extends State<CreateNoteTab> {
  final _noteService = NoteService();
  late Future<UserModel?> _userFuture = AuthService().getCurrentUserModel();
  Stream<List<NoteModel>>? _notesStream;

  void _message(String message) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openCreateNoteDialog() async {
    try {
      final user = await _userFuture;
      if (!mounted) return;
      if (user == null) {
        _message('Please sign in again.');
        return;
      }
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _NoteDialog(user: user, service: _noteService),
      );
      if (saved == true) _message('Note created successfully!');
    } catch (error) {
      _message('Unable to create note: $error');
    }
  }

  Future<void> _deleteNote(NoteModel note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm Delete'),
        content: Text("Delete the note '${note.title}'?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _noteService.deleteNote(note.id);
      _message('Note deleted successfully!');
    } catch (error) {
      _message('Unable to delete note: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: FutureBuilder<UserModel?>(
      future: _userFuture,
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting)
          return const Center(child: CircularProgressIndicator());
        if (userSnapshot.hasError || userSnapshot.data == null) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Unable to load your notes: ${userSnapshot.error ?? 'Please sign in again.'}',
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _userFuture = AuthService().getCurrentUserModel();
                    _notesStream = null;
                  }),
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }
        _notesStream ??= _noteService.getNotesByUser(userSnapshot.data!.id);
        return StreamBuilder<List<NoteModel>>(
          stream: _notesStream,
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return Center(
                child: Text('Unable to load notes: ${snapshot.error}'),
              );
            if (!snapshot.hasData)
              return const Center(child: CircularProgressIndicator());
            final notes = snapshot.data!;
            if (notes.isEmpty)
              return const Center(child: Text('No notes found'));
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: notes.length,
              itemBuilder: (context, index) {
                final note = notes[index];
                return Card(
                  child: ListTile(
                    title: Text(note.title),
                    subtitle: Text(note.content),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _deleteNote(note),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    ),
    floatingActionButton: FloatingActionButton(
      backgroundColor: AppColors.primaryColor,
      onPressed: _openCreateNoteDialog,
      child: const Icon(Icons.add, color: Colors.white),
    ),
  );
}

class _NoteDialog extends StatefulWidget {
  final UserModel user;
  final NoteService service;
  const _NoteDialog({required this.user, required this.service});
  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _content = TextEditingController();
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.createNote(
        NoteModel(
          title: _title.text.trim().toUpperCase(),
          content: _content.text.trim(),
          createdById: widget.user.id,
          createdByName: widget.user.name,
          createdAt: DateTime.now(),
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = 'Unable to save note: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: const Text('Add New Note'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomTextFormField(
                controller: _title,
                label: 'Note Title',
                hintText: 'Meeting notes...',
                obscureText: false,
                keyboardType: TextInputType.text,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Please enter a title'
                    : null,
              ),
              CustomTextFormField(
                controller: _content,
                label: 'Content',
                hintText: 'Write your note...',
                maxLines: 3,
                obscureText: false,
                keyboardType: TextInputType.multiline,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Please enter content'
                    : null,
              ),
              if (_error != null)
                Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        if (_saving)
          const CircularProgressIndicator()
        else
          TextButton(onPressed: _save, child: const Text('Create Note')),
      ],
    ),
  );
}
