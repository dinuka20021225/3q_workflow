import 'date_value.dart';

class NoteModel {
  final String id;
  final String title;
  final String content;
  final String createdById;
  final String createdByName;
  final DateTime createdAt;

  NoteModel({
    this.id = '',
    required this.title,
    required this.content,
    required this.createdById,
    required this.createdByName,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'content': content,
      'createdById': createdById,
      'createdByName': createdByName,
      'createdAt': createdAt,
    };
  }

  static NoteModel fromMap(Map<String, dynamic> map, String documentId) {
    return NoteModel(
      id: documentId,
      title: map['title'] ?? '',
      content: map['content'] ?? '',
      createdById: map['createdById'] ?? '',
      createdByName: map['createdByName'] ?? '',
      createdAt:
          dateValue(map['createdAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
