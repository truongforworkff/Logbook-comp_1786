import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatStore {
  ChatStore(this.path);
  final String path;

  static Future<String> openPrivate() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Sign in first.');
    final ref = FirebaseFirestore.instance.doc('conversations/$uid');
    if (!(await ref.get(const GetOptions(source: Source.server))).exists) {
      await ref.set({});
    }
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Account changed. Sign in again.');
    }
    return ref.path;
  }

  CollectionReference<Map<String, dynamic>> get messages =>
      FirebaseFirestore.instance.collection('$path/messages');
  Stream<QuerySnapshot<Map<String, dynamic>>> watch() =>
      messages.orderBy('sentAt', descending: true).limit(100).snapshots();
  Stream<DocumentSnapshot<Map<String, dynamic>>?> latest() => messages
      .orderBy('sentAt', descending: true)
      .limit(1)
      .snapshots()
      .map((result) => result.docs.firstOrNull);

  static Stream<QuerySnapshot<Map<String, dynamic>>> eventChats(String uid) =>
      FirebaseFirestore.instance
          .collection('users/$uid/event_chats')
          .orderBy('joinedAt', descending: true)
          .limit(100)
          .snapshots();

  Future<void> send(String text, {bool announcement = false}) async {
    final user = FirebaseAuth.instance.currentUser;
    final value = text.trim();
    if (user == null) throw StateError('Sign in first.');
    if (value.isEmpty || value.length > 2000) {
      throw ArgumentError('Use 1–2000 characters.');
    }
    await messages.add({
      'senderId': user.uid,
      'text': value,
      'kind': announcement ? 'announcement' : 'message',
      'sentAt': FieldValue.serverTimestamp(),
    });
  }
}
