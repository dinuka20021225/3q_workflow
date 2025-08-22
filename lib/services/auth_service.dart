import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';
import '../exceptions/auth_exception.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ----- Admin emails ------
  static const List<String> _adminEmails = [
    'jiquilts@sltnet.lk',
    'hr3qji@gmail.com',
    '3qsales1@gmail.com',
    'infoji@sltnet.lk',
    '3qinfo4@gmail.com',
  ];

  /// Create a new user with email, password, name, and optional profile image
  Future<void> createUserWithEmailAndPassword({
    required String email,
    required String password,
    required String name,
    File? profileImage,
  }) async {
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final uid = userCredential.user!.uid;

      // Upload profile image if provided
      String profileImageUrl = '';
      if (profileImage != null) {
        profileImageUrl = await _uploadProfileImage(profileImage, uid);
      }

      await _saveUserData(
        uid: uid,
        email: email,
        name: name,
        profileImageUrl: profileImageUrl,
      );
    } on FirebaseAuthException catch (e) {
      print("FirebaseAuthException: ${e.code}");
      throw Exception(mapFirebaseAuthSignInException(e.code));
    } catch (e) {
      print("Unexpected error during user creation: $e");
      throw Exception("Failed to create user");
    }
  }

  /// Sign in user with email and password
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      print("FirebaseAuthException: ${e.code}");
      throw Exception(mapFirebaseAuthSignInException(e.code));
    } catch (e) {
      print("Unexpected error during sign-in: $e");
      throw Exception("Failed to sign in");
    }
  }

  /// Sign out the current user
  Future<void> signOut() async {
    try {
      await _auth.signOut();
      
    } catch (e) {
      print("Sign out error: $e");
      throw Exception("Failed to sign out");
    }
  }

  /// Send password reset email
  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      print("FirebaseAuthException: ${e.code}");
      throw Exception(mapFirebaseAuthSignInException(e.code));
    } catch (e) {
      print("Error sending password reset email: $e");
      throw Exception("Failed to reset password");
    }
  }

  /// Check if the current user is an admin
  Future<bool> isAdmin() async {
    final user = _auth.currentUser;
    if (user == null) return false;

    // First check against predefined admin emails
    if (_adminEmails.contains(user.email)) return true;

    // Then check Firestore flag
    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      return doc.data()?['isAdmin'] ?? false;
    } catch (e) {
      print("Error checking admin status: $e");
      return false;
    }
  }

  /// Get current Firebase user
  User? getCurrentUser() => _auth.currentUser;

  /// Get current user data as UserModel
  Future<UserModel?> getCurrentUserModel() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (!doc.exists) return null;
      return UserModel.fromJson(doc.data()!);
    } catch (e) {
      print("Error fetching user data: $e");
      throw Exception("Failed to load user data");
    }
  }

  /// Upload new profile image
  Future<String> uploadProfileImage(File imageFile, String userId) async {
    return await _uploadProfileImage(imageFile, userId);
  }

  /// Internal method: Upload profile image to Firebase Storage
  Future<String> _uploadProfileImage(File imageFile, String userId) async {
    try {
      final ref = _storage.ref().child('profile_images/$userId.jpg');
      await ref.putFile(imageFile);
      return await ref.getDownloadURL();
    } catch (e) {
      print("Profile image upload error: $e");
      throw Exception("Failed to upload profile image");
    }
  }

  /// Internal method: Save user data to Firestore
  Future<void> _saveUserData({
    required String uid,
    required String email,
    required String name,
    required String profileImageUrl,
  }) async {
    try {
      final timestamp = FieldValue.serverTimestamp();
      await _firestore.collection('users').doc(uid).set({
        'id': uid,
        'email': email,
        'name': name,
        'profilePictureUrl': profileImageUrl,
        'createdAt': timestamp,
        'updatedAt': timestamp,
        'isAdmin': _adminEmails.contains(email),
      });
    } catch (e) {
      print("Firestore save error: $e");
      throw Exception("Failed to save user data");
    }
  }

  Stream<UserModel> getCurrentUserStream() {
    return _auth.authStateChanges().asyncMap((user) async {
      if (user != null) {
        try {
          final doc = await _firestore.collection('users').doc(user.uid).get();
          if (doc.exists) {
            return UserModel.fromJson({...doc.data()!, 'id': doc.id});
          }
        } catch (e) {
          print("Error fetching user data: $e");
        }
      }
      return UserModel
          .empty(); // You'll need to add this factory method to UserModel
    });
  }
}
