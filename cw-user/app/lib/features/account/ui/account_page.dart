import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/account_store.dart';
import '../../chat/ui/chat_page.dart';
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
  String error = '';
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate() || busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await AccountStore().signIn(
        email.text,
        password.text,
        name: register ? name.text : null,
      );
      if (mounted && widget.returnAfterSignIn) Navigator.pop(context, true);
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => error = e.message ?? 'Could not sign in.');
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Account')),
    body: StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, auth) {
        final user = auth.data;
        if (auth.connectionState == ConnectionState.waiting ||
            (user != null && busy)) {
          return const Center(child: CircularProgressIndicator());
        }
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
                      user.email ??
                      'Account',
                ),
                Text('Role: ${profile.data?.data()?['role'] ?? 'Loading…'}'),
                SelectableText('User ID: ${user.uid}'),
                const Text(
                  'A new account is a participant. Contact Admin to request a speaker or manager role.',
                ),
                FilledButton(
                  onPressed: () async {
                    try {
                      final ref = FirebaseFirestore.instance
                          .collection('conversations')
                          .doc(user.uid);
                      if (!(await ref.get()).exists) await ref.set({});
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Could not open private chat. Check your connection and retry.',
                            ),
                          ),
                        );
                      }
                      return;
                    }
                    if (!context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => ChatPage(
                          path: 'conversations/${user.uid}',
                          title: 'Chat with Admin',
                        ),
                      ),
                    );
                  },
                  child: const Text('Chat privately with Admin'),
                ),
                OutlinedButton(
                  onPressed: () async {
                    try {
                      await PushNotifications.enable();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Notifications enabled'),
                          ),
                        );
                      }
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Could not enable notifications. Check Android permissions and Firebase configuration.',
                            ),
                          ),
                        );
                      }
                    }
                  },
                  child: const Text('Enable message notifications'),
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
