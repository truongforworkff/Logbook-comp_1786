import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventa_user/app.dart';
import 'package:eventa_user/features/agenda/logic/agenda_controller.dart';

import 'support/memory_favourites.dart';
import 'support/memory_schedule.dart';
import 'support/fixture_catalog.dart';

Future<AgendaController> start(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final controller = AgendaController(
    catalog: FixtureCatalog(),
    schedule: MemorySchedule(),
    favourites: MemoryFavourites(),
  );
  await tester.pumpWidget(EventaApp(controller: controller));
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets('guest can find messages and public notification settings', (
    tester,
  ) async {
    final controller = await start(tester);
    await tester.tap(find.byTooltip('Messages'));
    await tester.pumpAndSettle();
    expect(find.text('Chat with Admin'), findsOneWidget);
    expect(find.text('Join event group'), findsOneWidget);
    expect(
      find.text('Sign in to send messages or join an event group.'),
      findsOneWidget,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.text('Public event updates'), findsOneWidget);
    expect(
      find.text('Sign in for Admin replies and group messages'),
      findsOneWidget,
    );
    controller.dispose();
  });

  testWidgets('featured excludes completed events, all keeps them', (
    tester,
  ) async {
    final controller = await start(tester);
    expect(find.text('5 events'), findsOneWidget);
    await tester.tap(find.byKey(const Key('browse-featured')));
    await tester.pumpAndSettle();
    expect(find.text('Featured events'), findsOneWidget);
    expect(find.text('5 events'), findsNothing);
    await tester.tap(find.byKey(const Key('browse-all')));
    await tester.pumpAndSettle();
    expect(find.text('5 events'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('search and category controls show matching events', (
    tester,
  ) async {
    final controller = await start(tester);
    expect(find.text('5 events'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('event-search')), 'NVIDIA');
    await tester.pumpAndSettle();
    expect(find.text('2 events'), findsOneWidget);
    await tester.tap(find.byKey(const Key('clear-search')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('category-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('category-Technology')));
    await tester.pumpAndSettle();
    expect(find.text('2 events'), findsOneWidget);
    expect(tester.takeException(), isNull);
    controller.dispose();
  });

  testWidgets(
    'favourite, detail and inline session route retain the same event',
    (tester) async {
      final controller = await start(tester);
      await tester.scrollUntilVisible(
        find.byKey(const Key('event-ignite-2026')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('event-ignite-2026')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('favourite-ignite-2026')));
      await tester.pumpAndSettle();
      expect(controller.saved, {'ignite-2026'});
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('session-ignite-2026-1')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('session-ignite-2026-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('session-title')), findsOneWidget);
      expect(find.text('Demo: AI agents trong doanh nghiệp'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('event-details-ignite-2026')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('tab-saved')));
      await tester.pumpAndSettle();
      expect(find.text('1 event'), findsOneWidget);
      expect(tester.takeException(), isNull);
      controller.dispose();
    },
  );

  testWidgets('empty favourites are clear and have an exploration action', (
    tester,
  ) async {
    final controller = await start(tester);
    await tester.tap(find.byKey(const Key('tab-saved')));
    await tester.pumpAndSettle();
    expect(find.text('No favourites yet'), findsOneWidget);
    expect(find.text('Explore events'), findsOneWidget);
    expect(tester.takeException(), isNull);
    controller.dispose();
  });
}
