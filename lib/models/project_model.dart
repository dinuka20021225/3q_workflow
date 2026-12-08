import 'date_value.dart';
import 'work_review.dart';

class ProjectModel {
  static const _unchangedDate = Object();
  final String? id;
  final String? departmentId;
  final String projectName;
  final String projectDescription;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? startedAt;
  final DateTime? deadlineAt;
  final bool isCompleted;
  final bool isUrgent;
  final DateTime? completedDate;
  final String createdById;
  final String createdByName;
  final bool reviewRequired;
  final ReviewState? review;
  final String? reviewEventId;

  ProjectModel({
    this.id,
    this.departmentId,
    required this.projectName,
    required this.projectDescription,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.startedAt,
    this.deadlineAt,
    this.isCompleted = false,
    this.isUrgent = false,
    this.completedDate, // Add this
    required this.createdById,
    required this.createdByName,
    this.reviewRequired = false,
    this.review,
    this.reviewEventId,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  // Add copyWith method
  ProjectModel copyWith({
    String? id,
    String? projectName,
    String? projectDescription,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isCompleted,
    bool? isUrgent,
    Object? completedDate = _unchangedDate,
    Object? deadlineAt = _unchangedDate,
    String? createdById,
    String? createdByName,
  }) {
    return ProjectModel(
      id: id ?? this.id,
      departmentId: departmentId,
      projectName: projectName ?? this.projectName,
      projectDescription: projectDescription ?? this.projectDescription,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      startedAt: startedAt,
      deadlineAt: identical(deadlineAt, _unchangedDate)
          ? this.deadlineAt
          : deadlineAt as DateTime?,
      isCompleted: isCompleted ?? this.isCompleted,
      isUrgent: isUrgent ?? this.isUrgent,
      completedDate: identical(completedDate, _unchangedDate)
          ? this.completedDate
          : completedDate as DateTime?,
      createdById: createdById ?? this.createdById,
      createdByName: createdByName ?? this.createdByName,
      reviewRequired: reviewRequired,
      review: review,
      reviewEventId: reviewEventId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'projectName': projectName,
      if (departmentId != null) 'departmentId': departmentId,
      'projectDescription': projectDescription,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      if (startedAt != null) 'startedAt': startedAt,
      if (deadlineAt != null) 'deadlineAt': deadlineAt,
      'isCompleted': isCompleted,
      'isUrgent': isUrgent,
      if (reviewRequired) 'reviewRequired': true,
      'completedDate': completedDate, // Add this
      'createdById': createdById,
      'createdByName': createdByName,
    };
  }

  factory ProjectModel.fromJson(Map<String, dynamic> json, {String? id}) {
    return ProjectModel(
      id: id ?? json['id'],
      departmentId: json['departmentId'] as String?,
      projectName: json['projectName'] as String? ?? '',
      projectDescription: json['projectDescription'] as String? ?? '',
      createdAt: dateValue(json['createdAt']) ?? DateTime.now(),
      updatedAt: dateValue(json['updatedAt']) ?? DateTime.now(),
      startedAt: dateValue(json['startedAt']),
      deadlineAt: dateValue(json['deadlineAt']),
      isCompleted: json['isCompleted'] as bool? ?? false,
      isUrgent: json['isUrgent'] == true,
      completedDate: dateValue(json['completedDate']), // Add this
      createdById: json['createdById'] as String? ?? '',
      createdByName: json['createdByName'] as String? ?? '',
      reviewRequired: json['reviewRequired'] == true,
      review: ReviewState.read(json['reviewStatus']),
      reviewEventId: json['reviewEventId'] as String?,
    );
  }
}
