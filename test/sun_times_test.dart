import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:orthodoxy_widget_365/greek_search.dart';
import 'package:orthodoxy_widget_365/main.dart';
import 'package:orthodoxy_widget_365/places.dart';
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

  // Times published by the US Naval Observatory (aa.usno.navy.mil), read on 26 December 2026.
  // Their rounding may fall on the other side of a half minute.
  const published = [
    (2026, 12, 26, 37.984, 23.728, '07:39', '17:12'), // Athens
    (2027, 3, 28, 37.984, 23.728, '07:17', '19:44'), // clock change
    (2027, 6, 21, 37.984, 23.728, '06:03', '20:51'),
    (2027, 10, 31, 37.984, 23.728, '06:49', '17:28'), // clock change
    (2026, 12, 26, 36.354, 25.473, '07:28', '17:09'), // Perissa, Santorini
    (2027, 6, 21, 36.354, 25.473, '06:01', '20:39'),
    (2027, 1, 6, 40.640, 22.944, '07:52', '17:16'), // Thessaloniki
    (2027, 9, 14, 40.640, 22.944, '07:08', '19:40'),
    (2027, 4, 15, 36.15, 29.59, '06:29', '19:35'), // Kastellorizo
    (2027, 8, 15, 39.62, 19.92, '06:52', '20:37'), // Corfu
    (2027, 2, 10, 35.166, 33.367, '06:38', '17:24'), // Nicosia
    (2027, 12, 5, 41.50, 26.53, '07:24', '16:44'), // Orestiada
  ];

  test('agrees with the published times', () {
    final found = <String>[];
    for (final (y, m, d, lat, lon, rise, set) in published) {
      final day = DateTime(y, m, d);
      final times = AstroEngine.getSunTimes(day, lat, lon, AstroEngine.greekUtcOffset(day));
      found.add('$y-$m-$d $lat: $times, published $rise $set');
      expect(minutes(times['sunrise']!), closeTo(minutes(rise), 1), reason: found.last);
      expect(minutes(times['sunset']!), closeTo(minutes(set), 1), reason: found.last);
    }
    // ignore: avoid_print
    print(found.join('\n'));
  });

  test('26 December 2026 in Athens and Santorini, as published', () {
    final day = DateTime(2026, 12, 26);
    expect(AstroEngine.sunTimes(day, Place.named('Αθήνα')), {'sunrise': '07:39', 'sunset': '17:12'});
    expect(AstroEngine.sunTimes(day, Place.named('Σαντορίνη'))['sunrise'], '07:28');
  });

  test('the list: Athens first, the rest in order, each once and inside Greece or Cyprus', () {
    expect(places.first.name, 'Αθήνα');
    final names = places.skip(1).map((p) => normalizeGreek(p.name)).toList();
    expect(names, [...names]..sort());
    expect(places.map((p) => p.name).toSet().length, places.length);
    for (final p in places) {
      expect(p.lat, inInclusiveRange(34.5, 41.8), reason: p.name);
      expect(p.lon, inInclusiveRange(19.3, 34.1), reason: p.name);
    }
  });

  test('finds places without accents, by town, island group or region', () {
    List<String> find(String q) => Place.search(q).map((p) => p.name).toList();
    expect(find('σαντ'), ['Σαντορίνη']);
    expect(find('ΘΗΡΑ'), ['Σαντορίνη']);
    expect(find('μυτιλ'), ['Λέσβος']);
    expect(find('κυπρος'), ['Λάρνακα', 'Λεμεσός', 'Λευκωσία', 'Πάφος']);
    expect(find('ξξξ'), isEmpty);
    expect(find(''), hasLength(places.length));
    expect(Place.named('Ατλαντίδα').name, 'Αθήνα');
  });
}
