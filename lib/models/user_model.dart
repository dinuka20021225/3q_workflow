import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String id;
  final String name;
  final String email;
  final String profilePictureUrl;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isAdmin;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.profilePictureUrl,
    required this.createdAt,
    required this.updatedAt,
    this.isAdmin = false,
  });

  // Factory constructor to create a UserModel instance from a JSON map.
  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      profilePictureUrl: json['profilePictureUrl'] as String? ?? '',
      createdAt: (json['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (json['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isAdmin: json['isAdmin'] ?? false,
    );
  }

  // Converts the UserModel instance to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'profilePictureUrl': profilePictureUrl,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'isAdmin': isAdmin,
    };
  }

  // Add this to your UserModel class:
  factory UserModel.empty() {
    return UserModel(
      id: '',
      name: '',
      email: '',
      profilePictureUrl: '',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      isAdmin: false,
    );
  }
}
