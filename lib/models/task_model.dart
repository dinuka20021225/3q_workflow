import 'date_value.dart';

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
    this.status = 'Not Started',
    this.assignedUserId,
    this.assignedUserName,
    this.assignedUserImage,
    this.actualEndDate,
  });

  static String normalizeStatus(String? value) {
    switch (value?.trim().toLowerCase()) {
      case 'completed':
        return 'Completed';
      case 'ongoing':
        return 'Ongoing';
      default:
        return 'Not Started';
    }
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'startDate': startDate,
      'endDate': endDate,
      'status': normalizeStatus(status),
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
      startDate: dateValue(json['startDate']) ?? DateTime.now(),
      endDate: dateValue(json['endDate']) ?? DateTime.now(),
      status: normalizeStatus(json['status'] as String?),
      assignedUserId: json['assignedUserId'],
      assignedUserName: json['assignedUserName'],
      assignedUserImage: json['assignedUserImage'],
      actualEndDate: dateValue(json['actualEndDate']),
    );
  }

  static TaskModel fromFirestore(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return TaskModel.fromJson({...doc.data(), 'id': doc.id});
  }
}
