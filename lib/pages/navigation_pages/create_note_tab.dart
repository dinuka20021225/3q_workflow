import 'package:material_ui/material_ui.dart';
import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/models/note_model.dart';
import 'package:_3q_workflow/services/note_service.dart';
import 'package:_3q_workflow/services/auth_service.dart';
import 'package:_3q_workflow/widgets/custom_button.dart';
import 'package:_3q_workflow/widgets/custom_text_field.dart';
import 'package:_3q_workflow/widgets/function.dart';

class CreateNoteTab extends StatefulWidget {
  const CreateNoteTab({super.key});

  @override
  State<CreateNoteTab> createState() => _CreateNoteTabState();
}

class _CreateNoteTabState extends State<CreateNoteTab> {
  final NoteService _noteService = NoteService();
  final AuthService _authService = AuthService();

  Future<void> _openCreateNoteDialog() async {
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final TextEditingController titleController = TextEditingController();
    final TextEditingController contentController = TextEditingController();
    bool isLoading = false;

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            Future<void> _createNote() async {
              if (formKey.currentState!.validate()) {
                setStateDialog(() => isLoading = true);
                try {
                  final userModel = await _authService.getCurrentUserModel();
                  if (userModel == null) throw Exception("User not found");

                  final note = NoteModel(
                    title: titleController.text.toUpperCase(),
                    content: contentController.text,
                    createdById: userModel.id,
                    createdByName: userModel.name,
                    createdAt: DateTime.now(),
                  );

                  await _noteService.createNote(note);

                  if (mounted) {
                    Navigator.pop(context); // close dialog
                    UtilsFunctions()
                        .showSnackBar(context, "Note created successfully!");
                  }
                } catch (e) {
                  UtilsFunctions()
                      .showSnackBar(context, "Failed to create note: $e");
                } finally {
                  setStateDialog(() => isLoading = false);
                }
              }
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              title: const Text("Add New Note"),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CustomTextFormField(
                        controller: titleController,
                        label: "Note Title",
                        hintText: "Meeting notes...",
                        validator: (value) =>
                            value!.isEmpty ? 'Please enter a title' : null,
                        obscureText: false,
                        keyboardType: TextInputType.text,
                      ),
                      const SizedBox(height: 15),
                      CustomTextFormField(
                        controller: contentController,
                        label: "Content",
                        hintText: "Write your note...",
                        maxLines: 3,
                        validator: (value) =>
                            value!.isEmpty ? 'Please enter content' : null,
                        obscureText: false,
                        keyboardType: TextInputType.text,
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Cancel"),
                ),
                isLoading
                    ? const CircularProgressIndicator(
                        color: AppColors.primaryColor)
                    : CustomButton(
                        text: "Create Note",
                        onPressed: _createNote,
                      ),
              ],
            );
          },
        );
      },
    );
  }

  // Note delete function
  Future<void> _deleteNote(String noteId) async {
    try {
      await _noteService.deleteNote(noteId);
      if (mounted) {
        UtilsFunctions().showSnackBar(context, "Note deleted successfully!");
      }
    } catch (error) {
      print("Note delete error: $error");
      if (mounted) {
        UtilsFunctions().showSnackBar(context, "Failed to delete note: $error");
      }
    }
  }

  // Confirmation dialog for deleting a note
  Future<void> _showDeleteConfirmationDialog(
      String noteId, String noteTitle) async {
    return showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Confirm Delete"),
          content:
              Text("Are you sure you want to delete the note '$noteTitle'?"),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () {
                _deleteNote(noteId);
                Navigator.of(context).pop();
              },
              child: const Text("Delete", style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder(
        future: _authService.getCurrentUserModel(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final user = snapshot.data!;
          return StreamBuilder<List<NoteModel>>(
            stream: _noteService.getNotesByUser(user.id),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child:
                      CircularProgressIndicator(color: AppColors.primaryColor),
                );
              }

              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return const Center(child: Text("No notes found"));
              }

              final notes = snapshot.data!;
              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: notes.length,
                itemBuilder: (context, index) {
                  final note = notes[index];
                  return Card(
                    elevation: 2,
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    child: ListTile(
                      title: Text(note.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      subtitle: Text(note.content),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            "${note.createdAt.day}/${note.createdAt.month}/${note.createdAt.year}",
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _showDeleteConfirmationDialog(
                                note.id, note.title),
                          ),
                        ],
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
}
