import 'date_value.dart';

class ProjectModel {
  static const _unchangedDate = Object();
  final String? id;
  final String projectName;
  final String projectDescription;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isCompleted;
  final DateTime? completedDate;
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
    Object? completedDate = _unchangedDate,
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
      completedDate: identical(completedDate, _unchangedDate)
          ? this.completedDate
          : completedDate as DateTime?,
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
      createdAt: dateValue(json['createdAt']) ?? DateTime.now(),
      updatedAt: dateValue(json['updatedAt']) ?? DateTime.now(),
      isCompleted: json['isCompleted'] as bool? ?? false,
      completedDate: dateValue(json['completedDate']), // Add this
      createdById: json['createdById'] as String? ?? '',
      createdByName: json['createdByName'] as String? ?? '',
    );
  }
}
