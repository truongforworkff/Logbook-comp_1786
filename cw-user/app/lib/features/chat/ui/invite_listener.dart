import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

import '../logic/event_invite.dart';
import 'group_access_page.dart';
import '../../agenda/logic/agenda_controller.dart';

class InviteListener extends StatefulWidget {
  const InviteListener({
    super.key,
    required this.child,
    required this.navigatorKey,
    required this.controller,
  });
  final Widget child;
  final AgendaController controller;
  final GlobalKey<NavigatorState> navigatorKey;
  @override
  State<InviteListener> createState() => _InviteListenerState();
}

class _InviteListenerState extends State<InviteListener> {
  final links = AppLinks();
  StreamSubscription<Uri>? subscription;
  String? last;
  @override
  void initState() {
    super.initState();
    links
        .getInitialLink()
        .then((uri) {
          if (uri != null) open(uri);
        })
        .catchError((Object _) {});
    subscription = links.uriLinkStream.listen(open, onError: (Object _) {});
  }

  void open(Uri uri) {
    if (!mounted || last == uri.toString()) return;
    final invite = EventInvite.parse(uri.toString());
    if (invite == null) return;
    last = uri.toString();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.navigatorKey.currentState?.push(
          MaterialPageRoute<void>(
            builder: (_) => GroupAccessPage(
              eventId: invite.eventId,
              inviteToken: invite.token,
              controller: widget.controller,
            ),
          ),
        );
      }
      last = null;
    });
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
