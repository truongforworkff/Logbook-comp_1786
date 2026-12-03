import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'features/account/data/account_session.dart';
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
  const demoMode = bool.fromEnvironment('EVENTA_WEB_DEMO');
  if (demoMode && !kIsWeb) {
    throw UnsupportedError(
      'EVENTA_WEB_DEMO is only available for the web demo.',
    );
  }
  const demoOptions = FirebaseOptions(
    apiKey: 'fake-demo-key',
    appId: '1:123:web:eventa-demo',
    messagingSenderId: '123',
    projectId: 'demo-eventa',
  );
  final options = demoMode
      ? demoOptions
      : DefaultFirebaseOptions.currentPlatform;
  if (options != null) {
    await Firebase.initializeApp(options: options);
    if (demoMode) {
      await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);
      FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8086);
    } else {
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
      );
    }
    AccountSession.start();
  }
  runApp(EventaApp(controller: AgendaController()));
}
