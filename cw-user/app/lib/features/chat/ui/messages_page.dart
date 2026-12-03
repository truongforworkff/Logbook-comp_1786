import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../account/ui/account_page.dart';
import '../../agenda/logic/agenda_controller.dart';
import '../data/chat_store.dart';
import '../data/group_store.dart';
import 'chat_page.dart';
import 'group_access_page.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key, required this.controller});

  final AgendaController controller;

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  late final auth = Firebase.apps.isEmpty ? null : FirebaseAuth.instance;
  late final users = auth?.authStateChanges();
  Stream<QuerySnapshot<Map<String, dynamic>>>? directory;
  String? directoryUid;
  bool opening = false;

  Future<bool> signInIfNeeded() async {
    if (auth == null) throw StateError('Chat is unavailable in this build.');
    if (auth!.currentUser != null) return true;
    final signedIn = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const AccountPage(returnAfterSignIn: true),
      ),
    );
    return signedIn == true && mounted;
  }

  Future<void> openChat({String? groupId}) async {
    if (opening) return;
    setState(() => opening = true);
    try {
      if (!await signInIfNeeded() || !mounted) return;
      String path;
      String title;
      bool canAnnounce = false;
      if (groupId == null) {
        path = await ChatStore.openPrivate();
        title = 'Chat with Admin';
      } else {
        final group = await GroupStore().enter(groupId, null);
        path = 'groups/$groupId';
        title = group.name;
        canAnnounce = group.canAnnounce;
      }
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ChatPage(path: path, title: title, canAnnounce: canAnnounce),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not open this conversation. Check access and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> groupsFor(String uid) {
    if (directoryUid != uid) {
      directoryUid = uid;
      directory = ChatStore.eventChats(uid);
    }
    return directory!;
  }

  Widget adminRow(String? uid) => _ConversationRow(
    key: ValueKey(uid ?? 'guest'),
    title: 'Chat with Admin',
    description: uid == null
        ? 'Sign in to message Admin'
        : 'Ask the organisers privately',
    path: uid == null ? null : 'conversations/$uid',
    icon: Icons.support_agent,
    enabled: !opening,
    onTap: openChat,
  );

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: users,
    initialData: auth?.currentUser,
    builder: (context, session) {
      final uid = session.data?.uid;
      if (uid == null) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [adminRow(null)],
        );
      }
      return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        key: ValueKey(uid),
        stream: groupsFor(uid),
        builder: (context, result) {
          final groups = result.data?.docs ?? const [];
          final names = {
            for (final event in widget.controller.events) event.id: event.name,
          };
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: groups.length + 2,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              if (i == 0) return adminRow(uid);
              if (i <= groups.length) {
                final id = groups[i - 1].id;
                return _ConversationRow(
                  key: ValueKey('$uid/$id'),
                  title: names[id] ?? 'Event chat',
                  description: 'Event group',
                  icon: Icons.groups_outlined,
                  path: 'groups/$id',
                  enabled: !opening,
                  onTap: () => openChat(groupId: id),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (result.hasError)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Event chats could not load. Check your connection.',
                      ),
                    )
                  else if (result.connectionState == ConnectionState.waiting)
                    const LinearProgressIndicator(),
                  TextButton.icon(
                    icon: const Icon(Icons.add_link),
                    label: const Text('Join with an invitation'),
                    onPressed: opening
                        ? null
                        : () => Navigator.push<void>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => GroupAccessPage(
                                controller: widget.controller,
                              ),
                            ),
                          ),
                  ),
                ],
              );
            },
          );
        },
      );
    },
  );
}

class _ConversationRow extends StatefulWidget {
  const _ConversationRow({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.path,
    required this.enabled,
    required this.onTap,
  });

  final String title, description;
  final IconData icon;
  final String? path;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_ConversationRow> createState() => _ConversationRowState();
}

class _ConversationRowState extends State<_ConversationRow> {
  late final latest = widget.path == null
      ? null
      : ChatStore(widget.path!).latest();

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>?>(
        stream: latest,
        builder: (context, snapshot) {
          final message = snapshot.data?.data();
          final text = message?['text'] as String?;
          final rawTime = message?['sentAt'];
          final time = rawTime is Timestamp ? rawTime.toDate().toLocal() : null;
          final locals = MaterialLocalizations.of(context);
          final stamp = time == null
              ? null
              : DateUtils.isSameDay(time, DateTime.now())
              ? locals.formatTimeOfDay(TimeOfDay.fromDateTime(time))
              : locals.formatShortDate(time);
          final colors = Theme.of(context).colorScheme;
          return Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 5,
              ),
              leading: CircleAvatar(
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                child: Icon(widget.icon),
              ),
              title: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                snapshot.hasError
                    ? 'Conversation unavailable'
                    : text ?? widget.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: stamp == null
                  ? const Icon(Icons.chevron_right)
                  : Text(stamp, style: Theme.of(context).textTheme.bodySmall),
              enabled: widget.enabled,
              onTap: widget.onTap,
            ),
          );
        },
      );
}
