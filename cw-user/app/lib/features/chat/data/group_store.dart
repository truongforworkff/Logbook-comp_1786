import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class GroupAccess {
  const GroupAccess(this.name, this.canAnnounce);
  final String name;
  final bool canAnnounce;
}

class GroupStore {
  final db = FirebaseFirestore.instance;

  Future<({bool exists, bool open})?> hostAccess(String id) async {
    try {
      final hosted = await db
          .doc('group_hosts/$id')
          .get(const GetOptions(source: Source.server));
      if (!hosted.exists) return null;
      final group = await db
          .doc('groups/$id')
          .get(const GetOptions(source: Source.server));
      return (
        exists: group.exists,
        open:
            group.data()?['enabled'] == true &&
            group.data()?['joinFromEvent'] == true,
      );
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  Future<void> createGroup(String id, String name) async {
    await db.runTransaction((transaction) async {
      final group = db.doc('groups/$id');
      if ((await transaction.get(group)).exists) {
        throw StateError('This event already has a group.');
      }
      transaction.set(group, {
        'name': String.fromCharCodes(name.trim().runes.take(120)),
        'enabled': true,
        'joinFromEvent': true,
        'managers': <String>[],
      });
    });
  }

  Future<GroupAccess> enter(String id, String? token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in first.');
    final group = await db
        .collection('groups')
        .doc(id)
        .get(const GetOptions(source: Source.server));
    final data = group.data();
    if (data == null || data['enabled'] != true) {
      throw StateError('The event group is not enabled.');
    }
    final member = group.reference.collection('members').doc(user.uid);
    final inboxEntry = db.doc('users/${user.uid}/event_chats/$id');
    final existingMember = await member.get(
      const GetOptions(source: Source.server),
    );
    if (!existingMember.exists) {
      final membership = await membershipFields(
        id,
        token,
        data['joinFromEvent'] == true,
      );
      await db.runTransaction((transaction) async {
        final recordedMember = await transaction.get(member);
        final recordedEntry = await transaction.get(inboxEntry);
        if (!recordedMember.exists) transaction.set(member, membership);
        if (!recordedEntry.exists) {
          transaction.set(inboxEntry, {
            'joinedAt': FieldValue.serverTimestamp(),
          });
        }
      });
    } else {
      await rememberChat(inboxEntry);
    }
    final profile = await db.collection('users').doc(user.uid).get();
    final canAnnounce =
        profile.data()?['role'] == 'manager' &&
        (data['managers'] as List? ?? []).contains(user.uid);
    return GroupAccess(data['name'] as String? ?? 'Event group', canAnnounce);
  }

  Future<void> rememberChat(DocumentReference<Map<String, dynamic>> entry) =>
      db.runTransaction((transaction) async {
        if (!(await transaction.get(entry)).exists) {
          transaction.set(entry, {'joinedAt': FieldValue.serverTimestamp()});
        }
      });

  Future<Map<String, dynamic>> membershipFields(
    String id,
    String? token,
    bool open,
  ) async {
    if (open && token == null) {
      return {};
    }
    if (token == null) {
      throw StateError('This group needs an invitation link or QR code.');
    }
    final invite = await db
        .doc('invites/$token')
        .get(const GetOptions(source: Source.server));
    if (invite.data()?['groupId'] != id) {
      throw StateError(
        'This invitation is no longer valid. Ask the organiser for a new link.',
      );
    }
    return {'invite': token};
  }
}
