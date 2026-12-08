import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:_3q_workflow/models/user_model.dart';

class UserService {
  final FirebaseFirestore _firestore;
  UserService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;
  CollectionReference get usersCollection => _firestore.collection('users');

  Future<List<UserModel>> getAllUsers() async {
    try {
      QuerySnapshot snapshot = await usersCollection.get();
      return snapshot.docs
          .map(
            (doc) => UserModel.fromJson({
              ...doc.data() as Map<String, dynamic>,
              'id': doc.id,
            }),
          )
          .toList();
    } catch (e) {
      // Handle error as needed
      rethrow;
    }
  }

  Stream<List<UserModel>> getUsersStream() {
    return _firestore.collection('users').snapshots().map(_mapSnapshotToUsers);
  }

  Stream<List<UserModel>> watchOwnProfile(String uid) =>
      _firestore.collection('users').doc(uid).snapshots().map((snapshot) {
        final data = snapshot.data();
        return data == null
            ? []
            : [
                UserModel.fromJson({...data, 'id': uid}),
              ];
      });

  Stream<List<UserModel>> watchDirectory() => _firestore
      .collection('userDirectory')
      .snapshots()
      .map(_mapSnapshotToUsers);

  Stream<UserModel?> watchDirectoryProfile(String uid) => _firestore
      .collection('userDirectory')
      .doc(uid)
      .snapshots()
      .map((snapshot) {
        final name = snapshot.data()?['name'];
        return name is String && name.trim().isNotEmpty
            ? UserModel.fromJson({'id': uid, 'name': name})
            : null;
      });

  Future<void> ensureDirectoryEntry(UserModel user) async {
    final entry = _firestore.collection('userDirectory').doc(user.id);
    await _firestore.runTransaction((transaction) async {
      if (!(await transaction.get(entry)).exists) {
        transaction.set(entry, {'name': user.name});
      }
    });
  }

  Stream<List<UserModel>> getDepartmentUsersStream(String departmentId) =>
      _firestore
          .collection('users')
          .where('departmentId', isEqualTo: departmentId)
          .snapshots()
          .map(_mapSnapshotToUsers);

  Future<void> updateName(String userId, String firstName, String lastName) {
    final first = firstName.trim();
    final last = lastName.trim();
    if (first.isEmpty || last.isEmpty) {
      throw ArgumentError('Enter your first and last name.');
    }
    final batch = _firestore.batch();
    final name = '$first $last';
    batch.update(_firestore.collection('users').doc(userId), {
      'name': name,
      'firstName': first,
      'lastName': last,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(_firestore.collection('userDirectory').doc(userId), {
      'name': name,
    });
    return batch.commit();
  }

  Future<void> syncVerifiedEmail(String userId, String email) =>
      _firestore.collection('users').doc(userId).update({'email': email});

  Future<void> deleteProfile(
    String userId, {
    bool removeMembership = false,
  }) async {
    await _firestore.runTransaction((transaction) async {
      if (removeMembership) {
        final member = _firestore.collection('memberships').doc(userId);
        final departmentId =
            (await transaction.get(member)).data()?['departmentId'] as String?;
        if (departmentId != null) {
          final department = _firestore
              .collection('departments')
              .doc(departmentId);
          if ((await transaction.get(department)).data()?['headUid'] ==
              userId) {
            transaction.update(department, {'headUid': null});
          }
          transaction.delete(member);
        }
      }
      transaction.delete(_firestore.collection('users').doc(userId));
      transaction.delete(_firestore.collection('userDirectory').doc(userId));
    });
  }

  List<UserModel> _mapSnapshotToUsers(QuerySnapshot snapshot) {
    return snapshot.docs.map((doc) {
      return UserModel.fromJson({
        ...doc.data() as Map<String, dynamic>,
        'id': doc.id,
      });
    }).toList();
  }
}
