import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';
import '../exceptions/auth_exception.dart';

class AuthService {
  final FirebaseAuth? _authClient;
  final FirebaseFirestore? _firestoreClient;

  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _authClient = auth,
      _firestoreClient = firestore;

  FirebaseAuth get _auth => _authClient ?? FirebaseAuth.instance;
  FirebaseFirestore get _firestore =>
      _firestoreClient ?? FirebaseFirestore.instance;

  /// Create a new user with email, password, and name.
  Future<void> createUserWithEmailAndPassword({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
  }) async {
    final first = firstName.trim();
    final last = lastName.trim();
    if (first.isEmpty || last.isEmpty) {
      throw const AuthException('Enter your first and last name.');
    }
    User? createdUser;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      createdUser = credential.user;
      if (createdUser == null)
        throw StateError('Account creation returned no user.');
      await _saveUserData(
        uid: createdUser.uid,
        email: email.trim(),
        firstName: first,
        lastName: last,
      );
    } catch (error) {
      // A failed profile save must not leave an unusable signed-in account.
      if (createdUser != null) {
        try {
          await createdUser.delete();
        } catch (_) {
          /* Preserve the original failure if cleanup is unavailable. */
        }
        await _auth.signOut();
      }
      if (error is FirebaseAuthException) {
        throw AuthException(mapFirebaseAuthSignInException(error.code));
      }
      throw const AuthException(
        'Unable to finish creating your account. Please try again or contact an administrator.',
      );
    }
  }

  /// Sign in user with email and password
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      print("FirebaseAuthException: ${e.code}");
      throw AuthException(mapFirebaseAuthSignInException(e.code));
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
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      print("FirebaseAuthException: ${e.code}");
      throw AuthException(mapFirebaseAuthSignInException(e.code));
    } catch (e) {
      print("Error sending password reset email: $e");
      throw Exception("Failed to reset password");
    }
  }

  /// Get current user data as UserModel
  Future<UserModel?> getCurrentUserModel() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (!doc.exists) {
        throw StateError(
          'Your account profile is missing. Please contact an administrator.',
        );
      }
      return UserModel.fromJson({...doc.data()!, 'id': doc.id});
    } catch (e) {
      print("Error fetching user data: $e");
      rethrow;
    }
  }

  /// Internal method: Save user data to Firestore
  Future<void> _saveUserData({
    required String uid,
    required String email,
    required String firstName,
    required String lastName,
  }) async {
    try {
      final timestamp = FieldValue.serverTimestamp();
      final batch = _firestore.batch();
      final name = '$firstName $lastName';
      batch.set(_firestore.collection('users').doc(uid), {
        'id': uid,
        'email': email,
        'name': name,
        'firstName': firstName,
        'lastName': lastName,
        'createdAt': timestamp,
        'updatedAt': timestamp,
        'isAdmin': false,
        'departmentId': null,
      });
      batch.set(_firestore.collection('userDirectory').doc(uid), {
        'name': name,
      });
      await batch.commit();
    } catch (e) {
      print("Firestore save error: $e");
      throw Exception("Failed to save user data");
    }
  }
}
