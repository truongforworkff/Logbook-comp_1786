import '../data/group_store.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../account/ui/account_page.dart';
import '../logic/event_invite.dart';
import 'chat_page.dart';
import '../../agenda/logic/agenda_controller.dart';
import '../../agenda/ui/event_details_page.dart';

class GroupAccessPage extends StatefulWidget {
  const GroupAccessPage({
    super.key,
    this.eventId,
    this.inviteToken,
    this.controller,
  });
  final String? eventId, inviteToken;
  final AgendaController? controller;
  @override
  State<GroupAccessPage> createState() => _GroupAccessPageState();
}

class _GroupAccessPageState extends State<GroupAccessPage> {
  final input = TextEditingController();
  bool busy = false;
  String error = '';
  @override
  void initState() {
    super.initState();
    if (widget.inviteToken != null && widget.eventId != null) {
      input.text =
          'eventa://event/${Uri.encodeComponent(widget.eventId!)}?invite=${widget.inviteToken}';
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> enter() async {
    if (busy) return;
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
      busy = true;
      error = '';
    });
    try {
      final invite = EventInvite.parse(input.text);
      if (input.text.trim().isNotEmpty && invite == null) {
        throw StateError('Paste a valid event invitation link.');
      }
      final id = invite?.eventId ?? widget.eventId;
      if (id == null) throw StateError('Paste a valid event invitation link.');
      if (widget.eventId != null && id != widget.eventId) {
        throw StateError('This link belongs to another event.');
      }
      final group = await GroupStore().enter(id, invite?.token);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ChatPage(
            path: 'groups/$id',
            title: group.name,
            canAnnounce: group.canAnnounce,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is StateError ? e.message.toString() : 'Could not enter the group. Check the invitation and your connection.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Event group')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Sign in to join an event group. A group is optional and is enabled by Admin for each event. Existing members can open the group without pasting the invitation again.',
        ),
        TextField(
          controller: input,
          decoration: const InputDecoration(
            labelText: 'Invitation link (if joining for the first time)',
          ),
        ),
        OutlinedButton(
          onPressed: () {
            final id = EventInvite.parse(input.text)?.eventId ?? widget.eventId;
            final controller = widget.controller;
            final matches =
                controller?.events.where((event) => event.id == id).toList() ??
                [];
            if (controller == null || matches.isEmpty) {
              setState(
                () => error = 'Event not available yet. Return to Explore and refresh the catalogue.',
              );
              return;
            }
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => EventDetailsPage(
                  event: matches.first,
                  controller: controller,
                ),
              ),
            );
          },
          child: const Text('View event without signing in'),
        ),
        if (error.isNotEmpty)
          Text(error, style: const TextStyle(color: Colors.red)),
        FilledButton(
          onPressed: busy ? null : enter,
          child: Text(busy ? 'Opening…' : 'Open group / sign in'),
        ),
      ],
    ),
  );
}
