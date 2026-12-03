import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../account/ui/account_page.dart';
import '../data/waitlist_store.dart';

class WaitlistPage extends StatefulWidget {
  const WaitlistPage({
    super.key,
    required this.eventId,
    required this.eventName,
    required this.eventEnded,
  });

  final String eventId;
  final String eventName;
  final bool eventEnded;

  @override
  State<WaitlistPage> createState() => _WaitlistPageState();
}

class _WaitlistPageState extends State<WaitlistPage> {
  late final store = WaitlistStore(widget.eventId);
  late Stream<bool> open = store.watchOpen();
  Stream<String?>? entry;
  String? watchedUid;
  bool busy = false;
  String? error;

  Future<void> _change(String uid, {required bool join}) async {
    if (busy || FirebaseAuth.instance.currentUser?.uid != uid) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (join) {
        await store.join(uid);
      } else {
        await store.leave(uid);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not update the waitlist. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Event waitlist')),
    body: Firebase.apps.isEmpty
        ? const Center(child: Text('Waitlist is unavailable on this device.'))
        : StreamBuilder<User?>(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, account) {
              final uid = account.data?.uid;
              if (watchedUid != uid) {
                watchedUid = uid;
                entry = uid == null ? null : store.watchStatus(uid);
              }
              return StreamBuilder<bool>(
                stream: open,
                builder: (context, availability) {
                  if (availability.hasError) return _retry();
                  if (!availability.hasData ||
                      account.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final acceptsEntries =
                      availability.data! && !widget.eventEnded;
                  if (uid == null) {
                    return _body(
                      acceptsEntries
                          ? 'Sign in to join the waitlist.'
                          : 'This waitlist is closed.',
                      acceptsEntries
                          ? FilledButton(
                              onPressed: () => Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AccountPage(
                                    returnAfterSignIn: true,
                                  ),
                                ),
                              ),
                              child: const Text('Sign in'),
                            )
                          : null,
                    );
                  }
                  return StreamBuilder<String?>(
                    key: ValueKey(uid),
                    stream: entry,
                    builder: (context, status) {
                      if (status.hasError) return _retry();
                      if (status.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (status.data == 'approved') {
                        return _body(
                          'Approved. You can attend this event.',
                          null,
                        );
                      }
                      if (status.data == 'waiting') {
                        return _body(
                          'You’re on the waitlist. Check here for approval.',
                          OutlinedButton(
                            onPressed: busy
                                ? null
                                : () => _change(uid, join: false),
                            child: const Text('Leave waitlist'),
                          ),
                        );
                      }
                      return _body(
                        acceptsEntries
                            ? 'Request a spot. Joining does not confirm attendance.'
                            : 'This waitlist is closed.',
                        acceptsEntries
                            ? FilledButton(
                                onPressed: busy
                                    ? null
                                    : () => _change(uid, join: true),
                                child: const Text('Join waitlist'),
                              )
                            : null,
                      );
                    },
                  );
                },
              );
            },
          ),
  );

  Widget _retry() => _body(
    'Could not load the waitlist.',
    OutlinedButton(
      onPressed: () => setState(() {
        open = store.watchOpen();
        final uid = watchedUid;
        entry = uid == null ? null : store.watchStatus(uid);
      }),
      child: const Text('Try again'),
    ),
  );

  Widget _body(String status, Widget? action) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text(widget.eventName, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      Semantics(liveRegion: true, child: Text(status)),
      if (error != null) ...[
        const SizedBox(height: 12),
        Semantics(liveRegion: true, child: Text(error!)),
      ],
      if (busy) ...[
        const SizedBox(height: 12),
        const LinearProgressIndicator(),
      ],
      if (action != null) ...[const SizedBox(height: 20), action],
    ],
  );
}
