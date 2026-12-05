import 'date_value.dart';

enum WorkspaceRole { owner, departmentHead, member, unassigned }

class UserModel {
  final String id;
  final String name;
  final String? firstName;
  final String? lastName;
  final String email;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isAdmin;
  final String? departmentId;

  UserModel({
    required this.id,
    required this.name,
    this.firstName,
    this.lastName,
    required this.email,
    required this.createdAt,
    required this.updatedAt,
    this.isAdmin = false,
    this.departmentId,
  });

  // Factory constructor to create a UserModel instance from a JSON map.
  factory UserModel.fromJson(Map<String, dynamic> json) {
    final firstName = (json['firstName'] as String?)?.trim();
    final lastName = (json['lastName'] as String?)?.trim();
    final displayName = [
      firstName,
      lastName,
    ].whereType<String>().where((part) => part.isNotEmpty).join(' ');
    return UserModel(
      id: json['id'] as String? ?? '',
      name: displayName.isEmpty ? (json['name'] as String? ?? '') : displayName,
      firstName: firstName,
      lastName: lastName,
      email: json['email'] as String? ?? '',
      createdAt: dateValue(json['createdAt']) ?? DateTime.now(),
      updatedAt: dateValue(json['updatedAt']) ?? DateTime.now(),
      isAdmin: json['isAdmin'] ?? false,
      departmentId: json['departmentId'] as String?,
    );
  }

  // Converts the UserModel instance to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      if (firstName != null) 'firstName': firstName,
      if (lastName != null) 'lastName': lastName,
      'email': email,
      'profilePictureUrl': '',
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'isAdmin': isAdmin,
      if (departmentId != null) 'departmentId': departmentId,
    };
  }

  String get editableFirstName {
    if (firstName != null) return firstName!;
    return name.trim().split(RegExp(r'\s+')).first;
  }

  String get editableLastName {
    if (lastName != null) return lastName!;
    return name.trim().split(RegExp(r'\s+')).skip(1).join(' ');
  }
}
