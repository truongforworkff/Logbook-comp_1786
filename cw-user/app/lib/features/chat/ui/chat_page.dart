import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/chat_store.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.path,
    required this.title,
    this.canAnnounce = false,
  });
  final String path, title;
  final bool canAnnounce;
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final input = TextEditingController();
  late final openedUid = FirebaseAuth.instance.currentUser?.uid;
  late final store = ChatStore(widget.path);
  late Stream<QuerySnapshot<Map<String, dynamic>>> stream = store.watch();
  bool sending = false, announcement = false;
  String error = '';
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (sending || input.text.trim().isEmpty) return;
    setState(() {
      sending = true;
      error = '';
    });
    try {
      await store.send(input.text, announcement: announcement);
      if (mounted) {
        input.clear();
        setState(() => announcement = false);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Message not sent. Check your connection and group access, then retry.',
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, account) {
        if (openedUid == null || account.data?.uid != openedUid) {
          return const Center(
            child: Text('Sign in again to open this conversation.'),
          );
        }
        return Column(
          children: [
            Expanded(
              child: StreamBuilder(
                stream: stream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    final denied =
                        snapshot.error is FirebaseException &&
                        (snapshot.error as FirebaseException).code ==
                            'permission-denied';
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              denied
                                  ? 'This conversation is unavailable. Check that you still have access.'
                                  : 'Could not load messages. Check your connection.',
                              textAlign: TextAlign.center,
                            ),
                            TextButton(
                              onPressed: () =>
                                  setState(() => stream = store.watch()),
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final docs = snapshot.data!.docs;
                  if (docs.isEmpty) {
                    return const Center(child: Text('No messages yet.'));
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    reverse: true,
                    itemCount: docs.length,
                    itemBuilder: (context, i) {
                      final m = docs[i].data();
                      final mine =
                          m['senderId'] ==
                          FirebaseAuth.instance.currentUser?.uid;
                      return Align(
                        alignment: mine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: (MediaQuery.sizeOf(context).width * 0.76)
                                .clamp(180.0, 520.0)
                                .toDouble(),
                          ),
                          child: Card(
                            color: mine
                                ? Theme.of(context).colorScheme.primaryContainer
                                : Colors.white,
                            elevation: 0,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m['kind'] == 'announcement'
                                        ? 'Announcement'
                                        : mine
                                        ? 'You'
                                        : widget.path.startsWith(
                                            'conversations/',
                                          )
                                        ? 'Admin'
                                        : 'Member ${m['senderId'].toString().characters.take(6).toString()}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  SelectableText(m['text'] as String? ?? ''),
                                  if (docs[i].metadata.hasPendingWrites)
                                    const Text('Sending…')
                                  else if (m['sentAt']
                                      case final Timestamp time)
                                    Text(
                                      MaterialLocalizations.of(context)
                                          .formatTimeOfDay(
                                            TimeOfDay.fromDateTime(
                                              time.toDate().toLocal(),
                                            ),
                                          ),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            if (error.isNotEmpty)
              Padding(padding: const EdgeInsets.all(8), child: Text(error)),
            if (widget.canAnnounce)
              CheckboxListTile(
                value: announcement,
                onChanged: (v) => setState(() => announcement = v ?? false),
                title: const Text('Post as an announcement'),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: input,
                        enabled: !sending,
                        maxLength: 2000,
                        minLines: 1,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          hintText: 'Message',
                          counterText: '',
                          filled: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(18)),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Send message',
                      onPressed: sending ? null : send,
                      icon: const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
