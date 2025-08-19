import 'package:cloud_firestore/cloud_firestore.dart';

class ProjectModel {
  final String? id;
  final String projectName;
  final String projectDescription;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isCompleted;
  final DateTime? completedDate; // Add this
  final String createdById;
  final String createdByName;

  ProjectModel({
    this.id,
    required this.projectName,
    required this.projectDescription,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.isCompleted = false,
    this.completedDate, // Add this
    required this.createdById,
    required this.createdByName,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  // Add copyWith method
  ProjectModel copyWith({
    String? id,
    String? projectName,
    String? projectDescription,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isCompleted,
    DateTime? completedDate,
    String? createdById,
    String? createdByName,
  }) {
    return ProjectModel(
      id: id ?? this.id,
      projectName: projectName ?? this.projectName,
      projectDescription: projectDescription ?? this.projectDescription,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isCompleted: isCompleted ?? this.isCompleted,
      completedDate: completedDate ?? this.completedDate,
      createdById: createdById ?? this.createdById,
      createdByName: createdByName ?? this.createdByName,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'projectName': projectName,
      'projectDescription': projectDescription,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'isCompleted': isCompleted,
      'completedDate': completedDate, // Add this
      'createdById': createdById,
      'createdByName': createdByName,
    };
  }

  factory ProjectModel.fromJson(Map<String, dynamic> json, {String? id}) {
    return ProjectModel(
      id: id ?? json['id'],
      projectName: json['projectName'] as String? ?? '',
      projectDescription: json['projectDescription'] as String? ?? '',
      createdAt: (json['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (json['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isCompleted: json['isCompleted'] as bool? ?? false,
      completedDate:
          (json['completedDate'] as Timestamp?)?.toDate(), // Add this
      createdById: json['createdById'] as String? ?? '',
      createdByName: json['createdByName'] as String? ?? '',
    );
  }
}
