import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AccountStore {
  final auth = FirebaseAuth.instance;
  final db = FirebaseFirestore.instance;
  Future<void> signIn(String email, String password, {String? name}) async {
    final credential = name == null
        ? await auth.signInWithEmailAndPassword(
            email: email.trim(),
            password: password,
          )
        : await auth.createUserWithEmailAndPassword(
            email: email.trim(),
            password: password,
          );
    final user = credential.user!;
    try {
      final ref = db.collection('users').doc(user.uid);
      var snapshot = await ref.get(const GetOptions(source: Source.server));
      if (!snapshot.exists) {
        await ref.set({
          'name': (name ?? email.split('@').first).trim(),
          'role': 'participant',
        });
        snapshot = await ref.get(const GetOptions(source: Source.server));
      }
      if (snapshot.data()?['role'] == 'admin') {
        await auth.signOut();
        throw StateError('Admin accounts must use the Eventa Admin app.');
      }
    } catch (_) {
      await auth.signOut();
      rethrow;
    }
  }
}
