import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:orthodoxy_widget_365/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final notificationCalls = <MethodCall>[];

  setUpAll(() async {
    await initializeDateFormatting('el_GR', null);
    // Real metrics: the default test font is far wider than the app's.
    final font = File('assets/fonts/GFSDidot-Regular.ttf').readAsBytesSync();
    await (FontLoader('GFSDidot')..addFont(Future.value(ByteData.sublistView(font)))).load();
  });

  setUp(() {
    notificationCalls.clear();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (call) async {
        notificationCalls.add(call);
        return call.method == 'initialize' ? true : null;
      },
    );
  });

  Future<void> pumpAt(WidgetTester tester, DateTime now, {double width = 390}) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(OrthodoxyApp(key: UniqueKey(), clock: () => now));
      for (var i = 0; i < 100 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
      }
    });
    await tester.pump();
  }

  testWidgets('shows the 2027 feasts on their own days', (tester) async {
    await pumpAt(tester, DateTime(2027, 5, 2, 10));
    expect(find.text('Κυριακή του Πάσχα'), findsOneWidget);
    await pumpAt(tester, DateTime(2027, 4, 12, 10));
    expect(find.text('Οσία Ανθούσα'), findsOneWidget);
  });

  testWidgets('announces a major feast across a month and year boundary', (tester) async {
    await pumpAt(tester, DateTime(2026, 12, 31, 10));
    expect(find.text('Αύριο: Μέγας Βασίλειος'), findsOneWidget);
    await pumpAt(tester, DateTime(2027, 5, 1, 10));
    expect(find.text('Αύριο: Κυριακή του Πάσχα'), findsOneWidget);
    await pumpAt(tester, DateTime(2027, 1, 2, 10));
    expect(find.textContaining('Αύριο:'), findsNothing);
  });

  for (final width in [300.0, 390.0]) {
    testWidgets('main card fits on every day of 2027 at $width px', (tester) async {
      final overflowing = <String>[];
      for (var d = DateTime(2027); d.year == 2027; d = DateTime(2027, d.month, d.day + 1)) {
        await pumpAt(tester, DateTime(2027, d.month, d.day, 10), width: width);
        final error = tester.takeException();
        if (error != null) overflowing.add('${d.month}/${d.day}: ${'$error'.split('\n').first}');
      }
      expect(overflowing, isEmpty);
    });
  }

  testWidgets('reminder goes to the next occurrence, 09:00 the day before', (tester) async {
    await pumpAt(tester, DateTime(2026, 12, 26, 10));
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Δημήτρης');
    await tester.pumpAndSettle();
    expect(find.text('Αγίου Δημητρίου του Μυροβλήτου'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.notifications_active_outlined).first);
    await tester.pumpAndSettle();

    final call = notificationCalls.singleWhere((c) => c.method == 'zonedSchedule');
    expect(call.arguments['id'], 20271026);
    final at = DateTime(2027, 10, 25, 9).toUtc().toIso8601String().substring(0, 19);
    expect(call.arguments['scheduledDateTime'], startsWith(at));
    expect((await SharedPreferences.getInstance()).getKeys(), {'2027-10-26'});
    expect(find.textContaining('26 Οκτωβρίου 2027'), findsOneWidget);
  });

  Future<void> openPanel(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pumpAndSettle();
  }

  testWidgets('sun times name their place; another one can be chosen and is remembered', (tester) async {
    final now = DateTime(2026, 12, 26, 10);
    SharedPreferences.setMockInitialValues({'2027-10-26': true});
    await pumpAt(tester, now, width: 300);
    await openPanel(tester);
    expect(find.text('Αθήνα'), findsOneWidget);
    expect(find.text('07:39'), findsOneWidget);

    await tester.tap(find.text('Αθήνα'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('place')), 'σαντο');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Σαντορίνη'));
    await tester.pumpAndSettle();
    expect(find.text('Σαντορίνη'), findsOneWidget);
    expect(find.text('07:28'), findsOneWidget);
    expect(find.text('Αναζήτηση...'), findsOneWidget);

    // Opened again: the same place, and it is not mistaken for a reminder
    await pumpAt(tester, now, width: 300);
    await openPanel(tester);
    expect(find.text('Σαντορίνη'), findsOneWidget);
    expect(find.text('07:28'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getKeys(), {'2027-10-26', 'place'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('random quotes have no reminder button', (tester) async {
    await pumpAt(tester, DateTime(2026, 12, 26, 10));
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.tap(find.text('Νέο'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.copy), findsWidgets);
    expect(find.byIcon(Icons.public), findsOneWidget);
    expect(find.byIcon(Icons.notifications_active_outlined), findsNothing);
  });
}
