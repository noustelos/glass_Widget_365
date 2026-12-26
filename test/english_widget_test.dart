import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:orthodoxy_widget_365/main.dart';
import 'package:orthodoxy_widget_365/words.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en_GB', null);
    final font = File('assets/fonts/GFSDidot-Regular.ttf').readAsBytesSync();
    await (FontLoader('GFSDidot')..addFont(Future.value(ByteData.sublistView(font)))).load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (call) async => call.method == 'initialize' ? true : null,
    );
  });

  Future<void> pumpAt(WidgetTester tester, DateTime now, {double width = 390}) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(OrthodoxyApp(key: UniqueKey(), clock: () => now, words: Words.english));
      for (var i = 0; i < 100 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
      }
    });
    await tester.pump();
  }

  /// Greek on the screen, other than the ancient text (which is in italics).
  List<String> greekShown(WidgetTester tester) => [
        for (final t in tester.widgetList<Text>(find.byType(Text)))
          if (t.style?.fontStyle != FontStyle.italic && RegExp('[Ͱ-Ͽἀ-῿]').hasMatch(t.data ?? '')) t.data!,
        for (final i in tester.widgetList<Icon>(find.byType(Icon)))
          if (RegExp('[Ͱ-Ͽ]').hasMatch(i.semanticLabel ?? '')) i.semanticLabel!,
      ];

  testWidgets('card, panel, search, places and calendar are in English', (tester) async {
    await pumpAt(tester, DateTime(2027, 1, 1, 10));
    expect(find.text('1 January'), findsOneWidget);
    expect(find.textContaining('Vasilis, Vasiliki,\n'), findsOneWidget);
    expect(find.text('Saint Basil the Great'), findsOneWidget);
    expect(find.text('Ἡ ἀγάπη οὐδέποτε ἐκπίπτει.'), findsOneWidget);
    expect(find.text('1 Corinthians 13:8'), findsOneWidget);
    expect(greekShown(tester), isEmpty);

    await tester.tap(find.textContaining('Vasilis, Vasiliki,\n'));
    await tester.pumpAndSettle();
    expect(find.text('Friday, 1 January 2027'), findsOneWidget);
    expect(find.text('Translation'), findsOneWidget);
    expect(find.text('Athens'), findsOneWidget);
    expect(greekShown(tester), isEmpty);

    await tester.tap(find.text('Translation'));
    await tester.pumpAndSettle();
    expect(find.text('Love never fails.'), findsWidgets);
    await tester.tap(find.text('Translation'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'nikos');
    await tester.pumpAndSettle();
    expect(find.text('6 December'), findsOneWidget);
    expect(find.text('Saint Nicholas, Bishop of Myra'), findsOneWidget);
    expect(greekShown(tester), isEmpty);

    await tester.tap(find.text('Athens'));
    await tester.pumpAndSettle();
    expect(greekShown(tester), isEmpty);
    await tester.enterText(find.byKey(const ValueKey('place')), 'corfu');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Corfu'));
    await tester.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getString('place'), 'Κέρκυρα'); // the same in both languages

    await tester.tap(find.byIcon(Icons.calendar_month));
    await tester.pumpAndSettle();
    expect(find.text('January 2027'), findsOneWidget);
    expect(tester.getCenter(find.text('M').first).dx, lessThan(tester.getCenter(find.text('S').first).dx));
    expect(greekShown(tester), isEmpty);
  });

  testWidgets('no English text is cut on the card, which shows four lines', (tester) async {
    final texts = (json.decode(File('assets/data/en.json').readAsStringSync()) as Map)['texts'] as Map;
    final cut = <String>[];
    for (final f in Directory('assets/data').listSync().whereType<File>()) {
      if (RegExp('(en|names|extra_quotes).json').hasMatch(f.path)) continue;
      for (final e in json.decode(f.readAsStringSync()) as List) {
        final painter = TextPainter(
          text: TextSpan(text: texts[e['quote']], style: const TextStyle(fontFamily: 'GFSDidot', fontSize: 300 * 0.05, fontStyle: FontStyle.italic)),
          textDirection: TextDirection.ltr, maxLines: 4, ellipsis: '…',
        )..layout(maxWidth: 300 * 0.88);
        if (painter.didExceedMaxLines) cut.add('${e['date'] ?? e['id']}: ${texts[e['quote']]}');
      }
    }
    expect(cut, isEmpty);
  });

  for (final width in [300.0, 390.0]) {
    for (var quarter = 1; quarter <= 4; quarter++) {
      testWidgets('English card fits on every day of 2027 at $width px, quarter $quarter', (tester) async {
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
}
