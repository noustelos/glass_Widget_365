import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:orthodoxy_widget_365/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reminders as an iPhone sees them. Android's are in widget_test.dart.
void main() {
  final calls = <MethodCall>[];
  bool allows = true;

  setUpAll(() => initializeDateFormatting('el_GR', null));

  setUp(() {
    calls.clear();
    allows = true;
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (call) async {
        calls.add(call);
        return switch (call.method) {
          'initialize' => true,
          'requestPermissions' => allows,
          'checkPermissions' => {for (final kind in ['Enabled', 'AlertEnabled', 'SoundEnabled', 'BadgeEnabled', 'ProvisionalEnabled', 'CriticalEnabled']) 'is$kind': allows},
          _ => null,
        };
      },
    );
  });

  Iterable<MethodCall> made(String method) => calls.where((c) => c.method == method);
  Future<Set<String>> saved() async => (await SharedPreferences.getInstance()).getKeys();

  Future<void> open(WidgetTester tester, DateTime now) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(OrthodoxyApp(key: UniqueKey(), clock: () => now));
      for (var i = 0; i < 100 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> find26October(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Δημήτρης');
    await tester.pumpAndSettle();
  }

  void onIPhone(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, body, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  final now = DateTime(2026, 12, 26, 10);

  onIPhone('permission is asked at the first bell, not when the app opens', (tester) async {
    await open(tester, now);
    expect(calls, isEmpty);

    await find26October(tester);
    await tester.tap(find.byIcon(Icons.notifications_active_outlined).first);
    await tester.pumpAndSettle();
    final start = made('initialize').single.arguments as Map;
    expect([start['requestAlertPermission'], start['requestSoundPermission'], start['requestBadgePermission']], everyElement(isFalse));
    expect(made('requestPermissions'), hasLength(1));
    expect(made('zonedSchedule').single.arguments['id'], 20271026);
    expect(await saved(), {'2027-10-26'});
  });

  onIPhone('without permission nothing is saved, and the message says what to do', (tester) async {
    allows = false;
    await open(tester, now);
    await find26October(tester);
    await tester.tap(find.byIcon(Icons.notifications_active_outlined).first);
    await tester.pumpAndSettle();
    expect(made('zonedSchedule'), isEmpty);
    expect(await saved(), isEmpty);
    expect(find.textContaining('αποθηκεύτηκε'), findsNothing);
    expect(find.textContaining('Ρυθμίσεις'), findsOneWidget);
  });

  onIPhone('a second tap cancels the notification itself', (tester) async {
    await open(tester, now);
    await find26October(tester);
    await tester.tap(find.byIcon(Icons.notifications_active_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.notifications_active).first);
    await tester.pumpAndSettle();
    expect(made('cancel').single.arguments, 20271026);
    expect(await saved(), isEmpty);
  });

  onIPhone('opening the app sets the coming reminders anew and forgets the past ones', (tester) async {
    SharedPreferences.setMockInitialValues({'2026-10-26': true, '2026-12-27': true, '2027-10-26': true, 'place': 'Πάτρα'});
    await open(tester, now);
    // The 27th: its reminder rang this morning, but the card still marks the day
    expect([for (final c in made('zonedSchedule')) c.arguments['id']], [20271026]);
    expect(made('zonedSchedule').single.arguments['body'], contains('Δημήτρης'));
    expect(made('requestPermissions'), isEmpty);
    expect(await saved(), {'2026-12-27', '2027-10-26', 'place'});
  });

  onIPhone('no reminder is set anew where notifications were turned off', (tester) async {
    allows = false;
    SharedPreferences.setMockInitialValues({'2027-10-26': true});
    await open(tester, now);
    expect(made('zonedSchedule'), isEmpty);
    expect(await saved(), {'2027-10-26'});
  });
}
