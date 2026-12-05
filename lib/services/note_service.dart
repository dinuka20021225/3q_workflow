import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:_3q_workflow/models/note_model.dart';

class NoteService {
  final FirebaseFirestore _firestore;

  NoteService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<void> createNote(NoteModel note) async {
    try {
      await _firestore.collection('notes').add(note.toMap());
    } catch (e) {
      throw Exception('Failed to create note: $e');
    }
  }

  Stream<List<NoteModel>> getNotesByUser(String userId) {
    return _firestore
        .collection('notes')
        .where('createdById', isEqualTo: userId)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs
                  .map((doc) => NoteModel.fromMap(doc.data(), doc.id))
                  .toList()
                ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
        );
  }

  Future<void> updateNote(String noteId, NoteModel note) async {
    try {
      await _firestore.collection('notes').doc(noteId).update(note.toMap());
    } catch (e) {
      throw Exception('Failed to update note: $e');
    }
  }

  Future<void> deleteNote(String noteId) async {
    try {
      await _firestore.collection('notes').doc(noteId).delete();
    } catch (e) {
      throw Exception('Failed to delete note: $e');
    }
  }
}
