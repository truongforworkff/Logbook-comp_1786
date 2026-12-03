import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/account_store.dart';
import '../../chat/ui/chat_page.dart';
import '../../chat/data/chat_store.dart';
import '../../notifications/ui/notifications_page.dart';
import '../../notifications/data/push_notifications.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key, this.returnAfterSignIn = false});
  final bool returnAfterSignIn;
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  final form = GlobalKey<FormState>();
  bool register = false, busy = false;
  bool openingChat = false;
  String error = '';
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!(form.currentState?.validate() ?? false)) return;
    await authenticate(
      () => AccountStore().signIn(
        email.text,
        password.text,
        name: register ? name.text : null,
      ),
    );
  }

  Future<void> authenticate(Future<void> Function() signIn) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await signIn();
      if (mounted && widget.returnAfterSignIn) Navigator.pop(context, true);
    } on GoogleSignInException catch (e) {
      if (mounted && e.code != GoogleSignInExceptionCode.canceled) {
        setState(
          () => error =
              'Google sign-in failed. Check your connection and try again.',
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted &&
          e.code != 'popup-closed-by-user' &&
          e.code != 'cancelled-popup-request') {
        setState(() => error = e.message ?? 'Could not sign in.');
      }
    } on StateError catch (e) {
      if (mounted) setState(() => error = e.message.toString());
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Could not load your account. Admin accounts use the Admin app.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openPrivateChat() async {
    setState(() => openingChat = true);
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open private chat. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => openingChat = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Account')),
    body: StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, auth) {
        final user = auth.data;
        if (user != null) {
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .snapshots(),
            builder: (context, profile) => ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  profile.data?.data()?['name'] as String? ??
                      profile.data?.data()?['displayName'] as String? ??
                      user.email ??
                      'Account',
                ),
                Text(
                  'Role: ${profile.data?.data()?['role'] ?? (profile.hasData ? 'participant' : 'Loading…')}',
                ),
                SelectableText('User ID: ${user.uid}'),
                const Text(
                  'A new account is a participant. Contact Admin to request a speaker or manager role.',
                ),
                FilledButton(
                  onPressed: openingChat ? null : openPrivateChat,
                  child: const Text('Chat privately with Admin'),
                ),
                OutlinedButton(
                  onPressed: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationsPage(),
                    ),
                  ),
                  child: const Text('Notifications'),
                ),
                TextButton(
                  onPressed: () async {
                    try {
                      await PushNotifications.signOut();
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Could not disconnect notifications. Reconnect and retry sign-out.',
                            ),
                          ),
                        );
                      }
                    }
                  },
                  child: const Text('Sign out'),
                ),
              ],
            ),
          );
        }
        return Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text(
                'Browsing events does not require an account. Sign in to join event groups or chat with Admin.',
              ),
              if (kIsWeb ||
                  defaultTargetPlatform == TargetPlatform.android) ...[
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => authenticate(AccountStore().signInWithGoogle),
                  child: const Text('Continue with Google'),
                ),
                const SizedBox(height: 12),
              ],
              if (register)
                TextFormField(
                  controller: name,
                  maxLength: 80,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Enter your name' : null,
                ),
              TextFormField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) => v != null && v.contains('@')
                    ? null
                    : 'Enter an email address',
              ),
              TextFormField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
                validator: (v) => v != null && v.length >= 6
                    ? null
                    : 'Use at least six characters',
              ),
              if (error.isNotEmpty)
                Text(error, style: const TextStyle(color: Colors.red)),
              FilledButton(
                onPressed: busy ? null : submit,
                child: Text(
                  busy
                      ? 'Please wait…'
                      : register
                      ? 'Create participant account'
                      : 'Sign in',
                ),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() => register = !register),
                child: Text(
                  register ? 'Already have an account?' : 'Create an account',
                ),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (!email.text.contains('@')) {
                          setState(() => error = 'Enter your email first.');
                          return;
                        }
                        try {
                          await FirebaseAuth.instance.sendPasswordResetEmail(
                            email: email.text.trim(),
                          );
                          if (mounted) {
                            setState(
                              () => error = 'If the account exists, a reset email has been sent.',
                            );
                          }
                        } catch (_) {
                          if (mounted) {
                            setState(
                              () => error =
                                  'Could not send the reset email. Try again.',
                            );
                          }
                        }
                      },
                child: const Text('Reset password'),
              ),
            ],
          ),
        );
      },
    ),
  );
}
