import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class GroupAccess {
  const GroupAccess(this.name, this.canAnnounce);
  final String name;
  final bool canAnnounce;
}

class GroupStore {
  Future<GroupAccess> enter(String id, String? token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in first.');
    final db = FirebaseFirestore.instance;
    final group = await db
        .collection('groups')
        .doc(id)
        .get(const GetOptions(source: Source.server));
    final data = group.data();
    if (data == null || data['enabled'] != true) {
      throw StateError('The event group is not enabled.');
    }
    final member = group.reference.collection('members').doc(user.uid);
    var joined = false;
    try {
      joined = (await member.get()).exists;
    } catch (_) {
      /* Membership requires an invitation on first entry. */
    }
    if (!joined) {
      if (token == null) {
        throw StateError(
          'Ask the organiser for an invitation link or QR code.',
        );
      }
      final invite = await db
          .collection('invites')
          .doc(token)
          .get(const GetOptions(source: Source.server));
      if (invite.data()?['groupId'] != id) {
        throw StateError(
          'This invitation is no longer valid. Ask the organiser for a new link.',
        );
      }
      await member.set({'invite': token});
    }
    final profile = await db.collection('users').doc(user.uid).get();
    final canAnnounce =
        profile.data()?['role'] == 'manager' &&
        (data['managers'] as List? ?? []).contains(user.uid);
    return GroupAccess(data['name'] as String? ?? 'Event group', canAnnounce);
  }
}
