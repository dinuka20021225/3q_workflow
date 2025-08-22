import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:_3q_workflow/models/user_model.dart';

class UserService {
  final CollectionReference usersCollection =
      FirebaseFirestore.instance.collection('users');
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<List<UserModel>> getAllUsers() async {
    try {
      QuerySnapshot snapshot = await usersCollection.get();
      return snapshot.docs
          .map((doc) => UserModel.fromJson(doc.data() as Map<String, dynamic>))
          .toList();
    } catch (e) {
      // Handle error as needed
      return [];
    }
  }

  Stream<List<UserModel>> getUsersStream() {
    return _firestore.collection('users').snapshots().map(_mapSnapshotToUsers);
  }

  List<UserModel> _mapSnapshotToUsers(QuerySnapshot snapshot) {
    return snapshot.docs.map((doc) {
      return UserModel.fromJson(
          {...doc.data() as Map<String, dynamic>, 'id': doc.id});
    }).toList();
  }
}
