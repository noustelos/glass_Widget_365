import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:orthodoxy_widget_365/date_dialog.dart';
import 'package:orthodoxy_widget_365/host_page.dart';
import 'package:orthodoxy_widget_365/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The names of 6 January on a card wide enough for two lines of them.
const _theophany = 'Φώτης, Φωτεινή,\nΘεοφάνης, Θεοφανία και\u00a06\u00a0ακόμη';

/// On a narrow card that also has the line about tomorrow.
const _narrow = 'Φώτης, Φωτεινή, Θεοφάνης και\u00a07\u00a0ακόμη';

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

  testWidgets('goes back to the first view when the page around it asks', (tester) async {
    await pumpAt(tester, DateTime(2027, 1, 6, 10));
    final panel = find.ancestor(of: find.byType(TextField), matching: find.byType(AnimatedOpacity)).first;
    expect(tester.widget<AnimatedOpacity>(panel).opacity, 0);

    await tester.tap(find.text(_theophany));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Νίκος');
    await tester.tap(find.byIcon(Icons.calendar_month));
    await tester.pumpAndSettle();
    expect(find.byType(DateDialog), findsOneWidget);

    homeRequest.ring();
    await tester.pumpAndSettle();
    expect(find.byType(DateDialog), findsNothing);
    expect(tester.widget<AnimatedOpacity>(panel).opacity, 0);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    expect(find.text(_theophany), findsOneWidget);
  });

  testWidgets('the calendar is Greek and its week starts on Monday', (tester) async {
    await pumpAt(tester, DateTime(2027, 1, 6, 10), width: 300);
    await tester.tap(find.text(_narrow));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.calendar_month));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ιανουάριος'), findsOneWidget);
    expect(find.text('Ακύρωση'), findsOneWidget);
    // The longest month is not cut in the narrowest widget
    for (var i = 0; i < 8; i++) {
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
    }
    expect(tester.renderObject<RenderParagraph>(find.text('Σεπτέμβριος 2027')).didExceedMaxLines, isFalse);
    for (var i = 0; i < 8; i++) {
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
    }
    // 4 January 2027 is a Monday: the first of its row
    final monday = tester.getCenter(find.text('4')), sunday = tester.getCenter(find.text('10'));
    expect(monday.dy, sunday.dy);
    expect(monday.dx, lessThan(sunday.dx));
    await tester.tap(find.text('17'));
    await tester.tap(find.text('ΟΚ'));
    await tester.pumpAndSettle();
    expect(find.text('17 Ιανουαρίου 2027'), findsOneWidget);

    // Another year: Pascha of 2029, typed
    await tester.tap(find.byIcon(Icons.calendar_month));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.descendant(of: find.byType(DateDialog), matching: find.byType(TextField)), '31/04/2029');
    await tester.testTextInput.receiveAction(TextInputAction.done); // Enter
    await tester.pumpAndSettle();
    expect(find.byType(DateDialog), findsOneWidget, reason: 'there is no 31 April');
    expect(tester.widget<TextField>(find.descendant(of: find.byType(DateDialog), matching: find.byType(TextField))).decoration!.errorText, isNotEmpty);
    await tester.enterText(find.descendant(of: find.byType(DateDialog), matching: find.byType(TextField)), '8/4/2029');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('8 Απριλίου 2029'), findsOneWidget);
    expect(find.text('Κυριακή του Πάσχα'), findsOneWidget);

    // A random quote has no date (the quotes load after the feasts)
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await tester.tap(find.text('Νέο'));
    await tester.pumpAndSettle();
    expect(find.text('8 Απριλίου 2029'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('moves to the new day at midnight', (tester) async {
    var now = DateTime(2027, 1, 5, 23, 59, 30);
    tester.view.physicalSize = const Size(380, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Outside runAsync, so that pump() moves the minute timer
    await tester.pumpWidget(OrthodoxyApp(clock: () => now));
    for (var i = 0; i < 100 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(find.text('5 Ιανουαρίου'), findsOneWidget);
    now = DateTime(2027, 1, 6, 0, 0, 10);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('6 Ιανουαρίου'), findsOneWidget);
    expect(find.text(_theophany), findsOneWidget);
    expect(find.text('Τετάρτη, 6 Ιανουαρίου 2027'), findsOneWidget);
  });

  testWidgets('search says when nothing is found, and a tap on a date opens the day', (tester) async {
    await pumpAt(tester, DateTime(2027, 1, 6, 10));
    await tester.tap(find.text(_theophany));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ξξξ');
    await tester.pumpAndSettle();
    expect(find.textContaining('Δεν βρέθηκε'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Νίκος');
    await tester.pumpAndSettle();
    await tester.tap(find.text('6 Δεκεμβρίου'));
    await tester.pumpAndSettle();
    expect(find.text('6 Δεκεμβρίου 2027'), findsOneWidget);
  });

  testWidgets('the translation switch is always in view beside copy and share', (tester) async {
    await pumpAt(tester, DateTime(2027, 1, 6, 10), width: 300);
    await tester.tap(find.text(_narrow));
    await tester.pumpAndSettle();
    final panel = find.ancestor(of: find.text('Μετάφραση'), matching: find.byType(GlassWidget)).first;
    final copy = find.descendant(of: panel, matching: find.byIcon(Icons.copy));
    for (final day in ['6/1/2027', '8/4/2029', '25/12/2028', '30/1/2027']) {
      await tester.tap(find.byIcon(Icons.calendar_month));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.descendant(of: find.byType(DateDialog), matching: find.byType(TextField)), day);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Μετάφραση').hitTestable(), findsOneWidget, reason: day);
      expect(copy.hitTestable(), findsOneWidget, reason: day);
      expect(tester.getCenter(find.text('Μετάφραση')).dy, closeTo(tester.getCenter(copy).dy, 2));
    }
    await tester.tap(find.text('Νέο')); // no overflow with a random quote either
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('copy and share send the text on the screen', (tester) async {
    final sent = <String>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') sent.add((call.arguments as Map)['text'] as String);
      return null;
    });
    messenger.setMockMethodCallHandler(share, (call) async {
      // The iPhone and the iPad open the sheet only if told which button it comes from
      final Map from = call.arguments as Map;
      expect(from['originWidth'] ?? 0, greaterThan(0));
      expect(Rect.fromLTWH(from['originX'], from['originY'], from['originWidth'], from['originHeight']), tester.getRect(find.widgetWithIcon(IconButton, Icons.share).hitTestable()));
      sent.add((call.arguments as Map)['text'] as String);
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      messenger.setMockMethodCallHandler(share, null);
    });
    const ancient = 'Οὗτός ἐστιν ὁ Υἱός μου ὁ ἀγαπητός', modern = 'Αυτός είναι ο αγαπημένος μου Υιός';
    Future<void> copyAndShare(String start) async {
      sent.clear();
      await tester.tap(find.byIcon(Icons.copy).hitTestable());
      await tester.tap(find.byIcon(Icons.share).hitTestable());
      await tester.pumpAndSettle();
      expect(sent, hasLength(2));
      expect(sent.first, allOf(startsWith(start), endsWith('\nΚατά Ματθαίον 3:17')));
      expect(sent.last, sent.first);
    }

    // The card's own drawer
    await pumpAt(tester, DateTime(2027, 1, 6, 10));
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await copyAndShare(ancient);
    await tester.tap(find.bySemanticsLabel('Μετάφραση').first, warnIfMissed: false);
    await tester.pumpAndSettle();
    await copyAndShare(modern);

    // The panel has a switch of its own
    await tester.tap(find.text(_theophany));
    await tester.pumpAndSettle();
    await copyAndShare(ancient);
    await tester.tap(find.text('Μετάφραση'));
    await tester.pumpAndSettle();
    await copyAndShare(modern);
  });

  test('typed dates are read day first, with any usual separator', () {
    for (final text in ['8/4/2029', '08/04/2029', '8.4.2029', '8-4-29', '8 4 2029', ' 08,04,29 ']) {
      expect(parseTypedDate(text), DateTime(2029, 4, 8), reason: text);
    }
    for (final text in ['', '8/4', '31/4/2029', '29/2/2029', '4/13/2029', 'αύριο']) {
      expect(parseTypedDate(text), isNull, reason: text);
    }
  });

  testWidgets('announces a major feast across a month and year boundary', (tester) async {
    await pumpAt(tester, DateTime(2026, 12, 31, 10));
    expect(find.text('Αύριο: Βασίλης, Βασιλική'), findsOneWidget);
    await pumpAt(tester, DateTime(2027, 5, 1, 10));
    expect(find.text('Αύριο: Κυριακή του Πάσχα'), findsOneWidget);
    await pumpAt(tester, DateTime(2027, 1, 2, 10));
    expect(find.textContaining('Αύριο:'), findsNothing);
  });

  testWidgets('names lead and the feast is smaller, except on the great days of the Easter cycle', (tester) async {
    double size(String text) => tester.widget<Text>(find.text(text)).style!.fontSize!;
    await pumpAt(tester, DateTime(2027, 1, 6, 10));
    expect(size(_theophany), greaterThan(size('Τα Άγια Θεοφάνεια') * 1.4));
    await pumpAt(tester, DateTime(2027, 5, 2, 10));
    expect(size('Κυριακή του Πάσχα'), greaterThan(tester.widget<Text>(find.textContaining('Τάσος, Αναστασία')).style!.fontSize!));

    // A tap opens the panel with every name of the day
    await pumpAt(tester, DateTime(2027, 1, 6, 10));
    await tester.tap(find.text(_theophany));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ουρανία'), findsOneWidget);
  });

  // By quarter, so that they can run side by side (--name "quarter 1").
  for (final width in [300.0, 390.0]) {
    for (var quarter = 1; quarter <= 4; quarter++) {
      testWidgets('main card fits on every day of 2027 at $width px, quarter $quarter', (tester) async {
        final overflowing = <String>[];
        final end = DateTime(2027, quarter * 3 + 1);
        for (var d = DateTime(2027, quarter * 3 - 2); d.isBefore(end); d = DateTime(2027, d.month, d.day + 1)) {
          await pumpAt(tester, DateTime(2027, d.month, d.day, 10), width: width);
          final error = tester.takeException();
          final room = tester.getSize(find.byKey(const ValueKey('quote'))).height;
          if (error != null || room < 26) overflowing.add('${d.month}/${d.day}: $room ${'$error'.split('\n').first}');
        }
        expect(overflowing, isEmpty);
      });
    }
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
    expect(notificationCalls.where((c) => c.method == 'requestNotificationsPermission'), hasLength(1));

    await tester.tap(find.byIcon(Icons.notifications_active).first);
    await tester.pumpAndSettle();
    expect(notificationCalls.singleWhere((c) => c.method == 'cancel').arguments['id'], 20271026);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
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
    expect(find.text('Μετάφραση'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_active_outlined), findsNothing);
  });
}
