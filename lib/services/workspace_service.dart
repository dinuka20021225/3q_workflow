import 'task_time_service.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:rxdart/rxdart.dart';

typedef WorkspaceAccess = ({
  bool owner,
  bool head,
  String? departmentId,
  String? ownerUid,
});
typedef DepartmentLabel = ({String name, String? headUid});

class WorkspaceService {
  WorkspaceService({FirebaseFirestore? firestore})
    : db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore db;
  CollectionReference<Map<String, dynamic>> get departments =>
      db.collection('departments');
  CollectionReference<Map<String, dynamic>> get members =>
      db.collection('memberships');
  DocumentReference<Map<String, dynamic>> get ownership =>
      db.collection('workspace').doc('ownership');

  Stream<WorkspaceAccess> watch(String uid) {
    return Rx.combineLatest2(
      ownership.snapshots(),
      members.doc(uid).snapshots(),
      (owner, member) => (
        owner: owner.data()?['ownerUid'] == uid,
        ownerUid: owner.data()?['ownerUid'] as String?,
        department: member.data()?['departmentId'] as String?,
      ),
    ).switchMap((access) {
      final id = access.department;
      if (id == null) {
        return Stream.value((
          owner: access.owner,
          ownerUid: access.ownerUid,
          head: false,
          departmentId: null,
        ));
      }
      return departments
          .doc(id)
          .snapshots()
          .map(
            (department) => (
              owner: access.owner,
              ownerUid: access.ownerUid,
              head: department.data()?['headUid'] == uid,
              departmentId: id,
            ),
          );
    });
  }

  Stream<Map<String, DepartmentLabel>> watchDepartmentLabels(
    WorkspaceAccess access,
  ) {
    DepartmentLabel label(Map<String, dynamic> data) => (
      name: data['name'] as String? ?? '',
      headUid: data['headUid'] as String?,
    );
    if (access.owner) {
      return departments.snapshots().map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            if (doc.data()['archived'] != true) doc.id: label(doc.data()),
        },
      );
    }
    final id = access.departmentId;
    if (id == null) return Stream.value({});
    return departments.doc(id).snapshots().map((snapshot) {
      final data = snapshot.data();
      return data == null || data['archived'] == true ? {} : {id: label(data)};
    });
  }

  Future<String> createDepartment(String name) async {
    final department = await departments.add({
      'name': name.trim(),
      'headUid': null,
      'archived': false,
    });
    return department.id;
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> pendingUsers() =>
      db.collection('users').where('departmentId', isNull: true).snapshots();

  Future<void> renameDepartment(String id, String name) =>
      departments.doc(id).update({'name': name.trim()});

  Future<void> clearHead(String departmentId) =>
      departments.doc(departmentId).update({'headUid': null});

  Future<void> removeDepartment(String id) async {
    final assigned = await members
        .where('departmentId', isEqualTo: id)
        .limit(1)
        .get();
    final projects = await db
        .collection('projects')
        .where('departmentId', isEqualTo: id)
        .limit(1)
        .get();
    if (assigned.docs.isNotEmpty || projects.docs.isNotEmpty) {
      throw StateError('Only empty departments can be deleted.');
    }
    await departments.doc(id).update({'archived': true, 'headUid': null});
  }

  Future<void> assignEmployee(
    String departmentId,
    String uid, {
    bool asHead = false,
  }) async {
    final member = members.doc(uid);
    final profile = db.collection('users').doc(uid);
    await db.runTransaction((transaction) async {
      final record = (await transaction.get(member)).data();
      if (record != null && record['departmentId'] != departmentId) {
        throw StateError(
          'This employee already belongs to another department.',
        );
      }
      if (record == null) {
        transaction.set(member, {'departmentId': departmentId});
        transaction.update(profile, {'departmentId': departmentId});
      }
      if (asHead)
        transaction.update(departments.doc(departmentId), {'headUid': uid});
    });
  }

  Future<void> changeEmployeeDepartment(
    String uid,
    String? departmentId,
  ) async {
    final member = members.doc(uid);
    final profile = db.collection('users').doc(uid);
    await db.runTransaction((transaction) async {
      final current =
          (await transaction.get(member)).data()?['departmentId'] as String?;
      if (current == departmentId) return;
      final oldDepartment = current == null ? null : departments.doc(current);
      final previous = oldDepartment == null
          ? null
          : await transaction.get(oldDepartment);
      final timer = (await transaction.get(
        db.collection('taskTimers').doc(uid),
      )).data();
      void Function()? stopTimer;
      if (timer != null) {
        final task = db
            .collection('projects')
            .doc(timer['projectId'] as String)
            .collection('tasks')
            .doc(timer['taskId'] as String);
        final taskData = (await transaction.get(task)).data();
        stopTimer = await TaskTimeService(db)
            .prepareStop(transaction, task, taskData);
      }
      stopTimer?.call();
      if (oldDepartment != null && previous?.data()?['headUid'] == uid) {
        transaction.update(oldDepartment, {'headUid': null});
      }
      if (departmentId == null) {
        transaction.delete(member);
      } else {
        transaction.set(member, {'departmentId': departmentId});
      }
      transaction.update(profile, {'departmentId': departmentId});
    });
  }
}
