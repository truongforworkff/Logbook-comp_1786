import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AccountStore {
  final auth = FirebaseAuth.instance;
  final db = FirebaseFirestore.instance;
  static Future<void>? _googleReady;

  Future<void> signInWithGoogle() async {
    final UserCredential credential;
    if (kIsWeb) {
      credential = await auth.signInWithPopup(GoogleAuthProvider());
    } else {
      final google = GoogleSignIn.instance;
      await (_googleReady ??= google.initialize());
      final account = await google.authenticate();
      final token = account.authentication.idToken;
      if (token == null) {
        throw StateError('Google sign-in did not return a credential.');
      }
      credential = await auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: token),
      );
    }
    await _ensureProfile(credential.user!);
  }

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
    await _ensureProfile(credential.user!, name: name);
  }

  Future<void> _ensureProfile(User user, {String? name}) async {
    try {
      final ref = db.collection('users').doc(user.uid);
      var snapshot = await ref.get(const GetOptions(source: Source.server));
      if (!snapshot.exists) {
        await ref.set({
          'name': String.fromCharCodes(
            (name ??
                    user.displayName ??
                    user.email?.split('@').first ??
                    'Participant')
                .trim()
                .runes
                .take(80),
          ),
          'role': 'participant',
        });
        snapshot = await ref.get(const GetOptions(source: Source.server));
      }
      if (snapshot.data()?['role'] == 'admin') {
        throw StateError('Admin accounts must use the Eventa Admin app.');
      }
    } catch (_) {
      await auth.signOut();
      rethrow;
    }
  }
}
