import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../account/ui/account_page.dart';
import '../../agenda/logic/agenda_controller.dart';
import '../data/chat_store.dart';
import 'chat_page.dart';
import 'group_access_page.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key, required this.controller});

  final AgendaController controller;

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  bool opening = false;
  String? error;

  Future<void> openPrivateChat() async {
    if (Firebase.apps.isEmpty) {
      setState(() => error = 'Messages are unavailable in this build.');
      return;
    }
    if (FirebaseAuth.instance.currentUser == null) {
      final signedIn = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => const AccountPage(returnAfterSignIn: true),
        ),
      );
      if (!mounted || signedIn != true) return;
    }
    setState(() {
      opening = true;
      error = null;
    });
    try {
      final path = await ChatStore.openPrivate();
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => ChatPage(path: path, title: 'Chat with Admin'),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not open private chat. Try again.');
      }
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Messages')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: Text('Sign in to send messages or join an event group.'),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.chat_bubble_outline),
            title: const Text('Chat with Admin'),
            subtitle: Text(
              opening ? 'Opening…' : 'Ask the organisers privately',
            ),
            trailing: const Icon(Icons.chevron_right),
            enabled: !opening,
            onTap: opening ? null : openPrivateChat,
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.groups_outlined),
            title: const Text('Join event group'),
            subtitle: const Text('Use an invitation link from the organiser'),
            trailing: const Icon(Icons.chevron_right),
            onTap: opening
                ? null
                : () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          GroupAccessPage(controller: widget.controller),
                    ),
                  ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Semantics(liveRegion: true, child: Text(error!)),
          ),
      ],
    ),
  );
}
