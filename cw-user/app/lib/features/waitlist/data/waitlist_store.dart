import 'package:cloud_firestore/cloud_firestore.dart';

class WaitlistStore {
  WaitlistStore(this.eventId, {FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final String eventId;
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get _queue =>
      _db.collection('waitlists').doc(eventId);

  DocumentReference<Map<String, dynamic>> _entry(String uid) =>
      _queue.collection('entries').doc(uid);

  Stream<bool> watchOpen() =>
      _queue.snapshots().map((snapshot) => snapshot.data()?['open'] == true);

  Stream<String?> watchStatus(String uid) =>
      _entry(uid)
          .snapshots()
          .map((snapshot) => snapshot.data()?['status'] as String?);

  Future<void> join(String uid) async {
    final profile = _db.collection('users').doc(uid);
    await _db.runTransaction((transaction) async {
      final existing = await transaction.get(_entry(uid));
      if (existing.exists) return;
      final account = await transaction.get(profile);
      final name = account.data()?['name'];
      if (name is! String || name.trim().isEmpty) {
        throw StateError('Finish setting up your account before joining.');
      }
      transaction.set(_entry(uid), {
        'name': name,
        'status': 'waiting',
        'queuedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> leave(String uid) async {
    await _db.runTransaction((transaction) async {
      final existing = await transaction.get(_entry(uid));
      if (existing.data()?['status'] == 'waiting') {
        transaction.delete(_entry(uid));
      }
    });
  }
}
