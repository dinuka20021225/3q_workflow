import 'package:cloud_firestore/cloud_firestore.dart';

class TaskModel {
  final String? id;
  final String title;
  final DateTime startDate;
  final DateTime endDate;
  final String status;
  final String? assignedUserId;
  final String? assignedUserName;
  final String? assignedUserImage;
  final DateTime? actualEndDate;

  TaskModel({
    this.id,
    required this.title,
    required this.startDate,
    required this.endDate,
    this.status = 'pending',
    this.assignedUserId,
    this.assignedUserName,
    this.assignedUserImage,
    this.actualEndDate,
  });

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'startDate': startDate,
      'endDate': endDate,
      'status': status,
      'assignedUserId': assignedUserId,
      'assignedUserName': assignedUserName,
      'assignedUserImage': assignedUserImage,
      'actualEndDate': actualEndDate,
    };
  }

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    return TaskModel(
      id: json['id'],
      title: json['title'] ?? '',
      startDate: (json['startDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endDate: (json['endDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: json['status'] ?? 'pending',
      assignedUserId: json['assignedUserId'],
      assignedUserName: json['assignedUserName'],
      assignedUserImage: json['assignedUserImage'],
      actualEndDate: (json['actualEndDate'] as Timestamp?)?.toDate(),
    );
  }

  static TaskModel fromFirestore(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return TaskModel.fromJson({...doc.data(), 'id': doc.id});
  }
}
