import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../notifications/data/push_notifications.dart';

class AccountSession {
  static StreamSubscription<User?>? _auth;
  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profile;
  static int _generation = 0;
  static void start() {
    _auth ??= FirebaseAuth.instance.authStateChanges().listen((user) async {
      final generation = ++_generation;
      await _profile?.cancel();
      if (generation != _generation) return;
      _profile = null;
      if (user == null) return;
      _profile = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots()
          .listen((profile) {
            if (profile.data()?['role'] == 'admin') {
              unawaited(
                PushNotifications.signOut().catchError(
                  (Object _) => FirebaseAuth.instance.signOut(),
                ),
              );
            } else if (profile.exists) {
              unawaited(PushNotifications.resume());
            }
          }, onError: (Object _) {});
    });
  }
}
