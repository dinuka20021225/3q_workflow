import 'package:cloud_firestore/cloud_firestore.dart';

class DailyWork {
  const DailyWork({
    this.items = const [],
    this.done = const {},
    this.submitted = false,
  });

  static const maxItems = 100;
  final List<String> items;
  final Set<String> done;
  final bool submitted;

  int get completed => items.where(done.contains).length;
  double get progress => items.isEmpty ? 0 : completed / items.length;
  String get summary => items.isEmpty
      ? 'No plan yet'
      : '${(progress * 100).round()}% · $completed of ${items.length} done';

  factory DailyWork.fromMap(Map<String, dynamic>? data) => DailyWork(
    items: (data?['items'] as List?)?.whereType<String>().toList() ?? const [],
    done: (data?['done'] as List?)?.whereType<String>().toSet() ?? const {},
    submitted: data?['submitted'] == true,
  );

  static DateTime today(DateTime now) =>
      now.toUtc().add(const Duration(hours: 5, minutes: 30));

  static String dayKey(DateTime day) =>
      '${day.year}${day.month.toString().padLeft(2, '0')}${day.day.toString().padLeft(2, '0')}';
}

class DailyWorkService {
  const DailyWorkService(this.db);

  final FirebaseFirestore db;

  CollectionReference<Map<String, dynamic>> _entries(String day) =>
      db.collection('dailyWork').doc(day).collection('entries');

  static String taskLabel(String project, String task) => '$project · $task';

  Future<void> deleteDraft(String day, String uid) =>
      _entries(day).doc(uid).delete();

  Future<void> deleteSubmitted(String day, String uid) =>
      db.runTransaction((transaction) async {
        final ref = _entries(day).doc(uid);
        if ((await transaction.get(ref)).data()?['submitted'] == true) {
          transaction.delete(ref);
        }
      });

  Future<void> logCompletion(
    Transaction transaction, {
    required String uid,
    required String departmentId,
    required String label,
  }) async {
    final day = DailyWork.dayKey(DailyWork.today(DateTime.now()));
    final ref = _entries(day).doc(uid);
    final draft = DailyWork.fromMap((await transaction.get(ref)).data());
    final alreadyPlanned = draft.items.contains(label);
    if (draft.submitted ||
        (!alreadyPlanned && draft.items.length >= DailyWork.maxItems))
      return;
    transaction.set(ref, {
      'departmentId': departmentId,
      'items': [...draft.items, if (!alreadyPlanned) label],
      'done': {...draft.done, label}.toList(),
      'submitted': false,
    });
  }

  Stream<DailyWork> watch(String day, String uid) =>
      _entries(day)
          .doc(uid)
          .snapshots()
          .map((doc) => DailyWork.fromMap(doc.data()));

  Stream<Map<String, DailyWork>> watchTeam(String day, {String? departmentId}) {
    final entries = _entries(day);
    final query = departmentId == null
        ? entries
        : entries
              .where('departmentId', isEqualTo: departmentId)
              .where('submitted', isEqualTo: true);
    return query.snapshots().map(
      (snapshot) => {
        for (final doc in snapshot.docs) doc.id: DailyWork.fromMap(doc.data()),
      },
    );
  }

  Future<void> change(
    String day,
    String uid,
    String? departmentId,
    DailyWork Function(DailyWork) update,
  ) {
    final ref = _entries(day).doc(uid);
    return db.runTransaction((transaction) async {
      final draft = DailyWork.fromMap((await transaction.get(ref)).data());
      if (draft.submitted)
        throw StateError('This day has already been submitted.');
      final next = update(draft);
      transaction.set(ref, {
        'departmentId': departmentId,
        'items': next.items,
        'done': next.done.toList(),
        'submitted': next.submitted,
      });
    });
  }
}
