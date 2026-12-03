import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'features/account/data/account_session.dart';
import 'features/chat/ui/group_access_page.dart';
import 'features/notifications/data/push_notifications.dart';
import 'shared/data/firebase_options.dart';
import 'features/agenda/logic/agenda_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFFF4F5F9),
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  final options = DefaultFirebaseOptions.currentPlatform;
  if (options != null) {
    await Firebase.initializeApp(options: options);
    AccountSession.start();
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
    );
  }
  final controller = AgendaController();
  runApp(EventaApp(controller: controller));
  if (options != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        PushNotifications.start((destination) {
          final navigator = eventaNavigatorKey.currentState;
          if (navigator == null) return;
          if (destination == 'events') {
            navigator.popUntil((route) => route.isFirst);
            controller.selectTab(AgendaTab.explore);
            controller.refreshAfterResume();
          } else if (destination.startsWith('group/')) {
            navigator.push<void>(
              MaterialPageRoute(
                builder: (_) => GroupAccessPage(
                  controller: controller,
                  eventId: destination.substring(6),
                ),
              ),
            );
          } else {
            navigator.popUntil((route) => route.isFirst);
            controller.selectTab(AgendaTab.chat);
          }
        }).catchError((Object _) {}),
      );
    });
  }
}
