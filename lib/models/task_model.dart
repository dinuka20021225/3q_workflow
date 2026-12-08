import 'date_value.dart';
import 'work_review.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

class TaskModel {
  final String? id;
  final String title;
  final DateTime startDate;
  final DateTime endDate;
  final String status;
  final String? assignedUserId;
  final String? assignedUserName;
  final DateTime? actualEndDate;
  final DateTime? actualStartDate;
  final DateTime? lastUpdated;
  final String? activeSessionId;
  final String? activeTimerUserId;
  final bool timeTrackingStarted;
  final ReviewState? review;
  final String? reviewEventId;

  bool get canWork => status != 'Completed' && review?.pending != true;
  bool get reviewLocked =>
      review?.pending == true || review == ReviewState.approved;
  String get visibleStatus =>
      review != null && review != ReviewState.approved ? review!.label : status;

  TaskModel({
    this.id,
    required this.title,
    required this.startDate,
    required this.endDate,
    this.status = 'Not Started',
    this.assignedUserId,
    this.assignedUserName,
    this.actualEndDate,
    this.actualStartDate,
    this.lastUpdated,
    this.activeSessionId,
    this.activeTimerUserId,
    this.timeTrackingStarted = false,
    this.review,
    this.reviewEventId,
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
      'assignedUserImage': null,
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
      actualEndDate: dateValue(json['actualEndDate']),
      actualStartDate: dateValue(json['actualStartDate']),
      lastUpdated: dateValue(json['lastUpdated']),
      activeSessionId: json['activeSessionId'] as String?,
      activeTimerUserId: json['activeTimerUserId'] as String?,
      timeTrackingStarted: json['timeTrackingStarted'] == true,
      review: ReviewState.read(json['reviewStatus']),
      reviewEventId: json['reviewEventId'] as String?,
    );
  }

  static TaskModel fromFirestore(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return TaskModel.fromJson({...doc.data(), 'id': doc.id});
  }
}
