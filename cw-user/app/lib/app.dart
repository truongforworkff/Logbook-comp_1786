import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'features/agenda/logic/agenda_controller.dart';
import 'features/agenda/ui/explore_shell.dart';
import 'shared/ui/app_theme.dart';
import 'features/chat/ui/invite_listener.dart';

final eventaNavigatorKey = GlobalKey<NavigatorState>();

class EventaApp extends StatelessWidget {
  const EventaApp({super.key, required this.controller});
  final AgendaController controller;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Eventa Explore',
    navigatorKey: eventaNavigatorKey,
    builder: (context, child) => InviteListener(
      controller: controller,
      navigatorKey: eventaNavigatorKey,
      child: child!,
    ),
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    locale: const Locale('en', 'GB'),
    supportedLocales: const [Locale('en', 'GB')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: ExploreShell(controller: controller),
  );
}
