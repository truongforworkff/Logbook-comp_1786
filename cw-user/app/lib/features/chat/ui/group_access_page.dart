import '../data/group_store.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';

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
  Future<({bool exists, bool open})?>? host;
  bool get signedIn =>
      Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null;

  String? get eventName {
    for (final event in widget.controller?.events ?? const []) {
      if (event.id == widget.eventId) return event.name;
    }
    return null;
  }

  void updateHost() {
    if (signedIn && widget.eventId != null) {
      host = GroupStore().hostAccess(widget.eventId!);
    }
  }

  String error = '';
  @override
  void initState() {
    super.initState();
    updateHost();
    if (widget.inviteToken != null) {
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
    if (Firebase.apps.isEmpty) {
      setState(() => error = 'Chat is unavailable in this build.');
      return;
    }
    if (!signedIn) {
      final signedIn = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => const AccountPage(returnAfterSignIn: true),
        ),
      );
      if (!mounted || signedIn != true) return;
      setState(updateHost);
    }
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final invite = EventInvite.parse(input.text);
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

  Future<void> createGroup() async {
    final id = widget.eventId;
    final name = eventName;
    if (id == null || name == null || busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await GroupStore().createGroup(id, name);
      if (mounted) setState(updateHost);
    } catch (_) {
      if (mounted)
        setState(
          () => error = 'Could not create the group. Check your event assignment and try again.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget hostActions() => FutureBuilder(
    future: host,
    builder: (context, snapshot) {
      final access = snapshot.data;
      if (access == null || eventName == null) return const SizedBox.shrink();
      if (!access.exists) {
        return OutlinedButton(
          onPressed: busy ? null : createGroup,
          child: const Text('Create event chat'),
        );
      }
      if (!access.open) return const SizedBox.shrink();
      return TextButton.icon(
        onPressed: busy
            ? null
            : () async {
                final link = Uri(
                  scheme: 'eventa',
                  host: 'event',
                  pathSegments: [widget.eventId!],
                );
                await Clipboard.setData(ClipboardData(text: link.toString()));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Event chat link copied')),
                  );
                }
              },
        icon: const Icon(Icons.copy_outlined),
        label: const Text('Copy event chat link'),
      );
    },
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(eventName ?? 'Event chat')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Join this event chat once it opens. Groups set to invitation-only require a link on your first visit.',
        ),
        TextField(
          controller: input,
          decoration: const InputDecoration(
            labelText: 'Invitation link (optional for open groups)',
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
          child: Text(
            busy
                ? 'Please wait…'
                : signedIn
                ? 'Join event chat'
                : 'Sign in to join chat',
          ),
        ),
        if (host != null) hostActions(),
      ],
    ),
  );
}
