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

  List<UserModel> _mapSnapshotToUsers(QuerySnapshot snapshot) {
    return snapshot.docs.map((doc) {
      return UserModel.fromJson({
        ...doc.data() as Map<String, dynamic>,
        'id': doc.id,
      });
    }).toList();
  }
}
