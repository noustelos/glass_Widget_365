import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:orthodoxy_widget_365/host_page.dart';
import 'package:orthodoxy_widget_365/look.dart';
import 'package:orthodoxy_widget_365/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrast(Color text, Color under) {
  final a = Color.alphaBlend(text, under).computeLuminance(), b = under.computeLuminance();
  return (max(a, b) + 0.05) / (min(a, b) + 0.05);
}

void main() {
  setUpAll(() async => initializeDateFormatting('el_GR', null));
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (call) async => call.method == 'initialize' ? true : null,
    );
  });
  tearDown(() => lightLook.value = false);

  test('the light look is easy to read on the light wallpaper of the site', () {
    const look = Look(1);
    // The wallpaper's colours behind the card and the open panel (365_FINAL_PROD/style.css, --wall-day)
    for (final wall in const [Color(0xFFFBF3E6), Color(0xFFF8E0C0), Color(0xFFF1C596)]) {
      final under = Color.alphaBlend(look.glass, wall);
      for (final color in [look.on(Colors.white), look.on(Colors.white70), look.on(Colors.white54), look.on(Colors.white38), look.on(Colors.white24), look.gold, look.quote, look.site]) {
        expect(_contrast(color, under), greaterThan(4.5), reason: '$color on $wall');
      }
    }
  });

  test('the dark look keeps the colours it had', () {
    const look = Look(0);
    expect(look.on(Colors.white70), Colors.white70);
    expect(look.gold, const Color(0xFFD4AF37));
    expect(look.quote, const Color(0xFFF7E29F));
  });

  testWidgets('the page around the widget changes its look', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(OrthodoxyApp(clock: () => DateTime(2027, 1, 6, 10)));
      for (var i = 0; i < 50 && find.text('6 Ιανουαρίου').evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });
    Color date() => tester.widget<Text>(find.text('6 Ιανουαρίου')).style!.color!;
    expect(date(), const Look(0).gold);
    hearHostPage('365orthodoxy:light');
    await tester.pumpAndSettle();
    expect(date(), const Look(1).gold);
    hearHostPage('365orthodoxy:dark');
    await tester.pumpAndSettle();
    expect(date(), const Look(0).gold);
  });
}
