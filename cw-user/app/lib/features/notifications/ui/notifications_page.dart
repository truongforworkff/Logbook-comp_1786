import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../account/ui/account_page.dart';
import '../data/push_notifications.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool events = false;
  bool messages = false;
  bool busy = true;
  String? error;

  User? get user =>
      Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    loadSettings();
  }

  Future<void> loadSettings() async {
    final eventAlerts = await PushNotifications.eventAlertsEnabled();
    final messageAlerts = await PushNotifications.messageAlertsEnabled();
    if (!mounted) return;
    setState(() {
      events = eventAlerts;
      messages = messageAlerts;
      busy = false;
    });
  }

  Future<void> changeSetting(Future<void> Function() change) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await change();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is StateError ? e.message.toString() : 'Could not update notifications. Check your connection and try again.',
        );
      }
    } finally {
      await loadSettings();
    }
  }

  Future<void> signIn() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const AccountPage(returnAfterSignIn: true),
      ),
    );
    if (mounted) await loadSettings();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (!PushNotifications.available)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Device notifications are available in the Android app.',
            ),
          ),
        Card(
          child: SwitchListTile(
            secondary: const Icon(Icons.event_outlined),
            title: const Text('Public event updates'),
            subtitle: const Text('New or updated events in Explore'),
            value: events,
            onChanged: busy || !PushNotifications.available
                ? null
                : (value) => changeSetting(
                    () => PushNotifications.setEventAlerts(value),
                  ),
          ),
        ),
        Card(
          child: user == null
              ? ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('Message alerts'),
                  subtitle: const Text(
                    'Sign in for Admin replies and group messages',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: Firebase.apps.isEmpty || busy ? null : signIn,
                )
              : SwitchListTile(
                  secondary: const Icon(Icons.chat_bubble_outline),
                  title: const Text('Message alerts'),
                  subtitle: const Text(
                    'Admin replies, group messages and announcements',
                  ),
                  value: messages,
                  onChanged: busy || !PushNotifications.available
                      ? null
                      : (value) => changeSetting(
                          () => PushNotifications.setMessageAlerts(value),
                        ),
                ),
        ),
        if (busy) const LinearProgressIndicator(),
        if (error != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Semantics(liveRegion: true, child: Text(error!)),
          ),
      ],
    ),
  );
}
