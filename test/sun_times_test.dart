import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:orthodoxy_widget_365/main.dart';
import 'package:timezone/data/latest.dart' as tz;

int minutes(String hhmm) {
  final parts = hhmm.split(':').map(int.parse).toList();
  return parts[0] * 60 + parts[1];
}

// Run with TZ=America/New_York (or any zone): the result must not change.
void main() {
  setUpAll(() async {
    tz.initializeTimeZones();
    await initializeDateFormatting('el_GR');
  });

  void expectSun(DateTime day, String sunrise, String sunset) {
    final times = AstroEngine.athensSunTimes(day);
    expect(minutes(times['sunrise']!), closeTo(minutes(sunrise), 3));
    expect(minutes(times['sunset']!), closeTo(minutes(sunset), 3));
  }

  test('winter day in Athens (UTC+2)', () {
    expectSun(DateTime(2027, 1, 1), '07:41', '17:16');
  });

  test('summer day in Athens (UTC+3)', () {
    expectSun(DateTime(2027, 6, 21), '06:03', '20:51');
  });

  test('clock change is applied on the day itself', () {
    final before = AstroEngine.athensSunTimes(DateTime(2027, 3, 27));
    final after = AstroEngine.athensSunTimes(DateTime(2027, 3, 28));
    expect(minutes(after['sunset']!) - minutes(before['sunset']!), closeTo(61, 2));
  });
}
