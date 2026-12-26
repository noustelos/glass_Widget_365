import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodoxy_widget_365/church_calendar.dart';

List<dynamic> _read(String name) =>
    json.decode(File('assets/data/$name.json').readAsStringSync()) as List<dynamic>;

ChurchCalendar loadCalendar() => ChurchCalendar(
      fixed: [for (final m in monthAssets) ..._read(m)],
      movable: _read('movable'),
      names: json.decode(File('assets/data/names.json').readAsStringSync()) as Map<String, dynamic>,
    );

void main() {
  final cal = loadCalendar();
  String saint(int y, int m, int d) => cal.entryFor(DateTime(y, m, d))!['saint'] as String;

  test('Pascha matches known years', () {
    expect(orthodoxPascha(2022), DateTime(2022, 4, 24));
    expect(orthodoxPascha(2024), DateTime(2024, 5, 5));
    expect(orthodoxPascha(2025), DateTime(2025, 4, 20));
    expect(orthodoxPascha(2026), DateTime(2026, 4, 12));
    expect(orthodoxPascha(2027), DateTime(2027, 5, 2));
    expect(orthodoxPascha(2028), DateTime(2028, 4, 16));
  });

  test('the names of the main saints of the day come first', () {
    String shown(int y, int m, int d, [int length = shownLength]) => shortNames(cal.entryFor(DateTime(y, m, d)), length: length);
    expect(shown(2027, 9, 1), startsWith('Συμεών, '));
    expect(shown(2027, 8, 16), 'Διομήδης, Γεράσιμος, Σταμάτης, Σταματία');
    expect(shown(2027, 8, 16, oneLine), 'Διομήδης, Γεράσιμος');
    expect(shown(2027, 8, 17), 'Μύρων, Στράτος, Λευκοθέα');
    expect(inTwoLines(shown(2027, 8, 16)), 'Διομήδης, Γεράσιμος,\nΣταμάτης, Σταματία');
    expect(inTwoLines(shown(2027, 8, 17)), 'Μύρων, Στράτος, Λευκοθέα');
  });

  test('no day ends in «κ.ά.», and the names left are counted', () {
    for (var d = DateTime(2027); d.year == 2027; d = DateTime(d.year, d.month, d.day + 1)) {
      final day = cal.entryFor(d), names = shortNames(day);
      expect(names, isNot(contains('κ.ά')));
      expect(namesLeft(day, names), names.isEmpty ? 0 : namesOf(day).length - names.split(', ').length, reason: '$d');
    }
    final august15 = cal.entryFor(DateTime(2027, 8, 15));
    expect(namesLeft(august15, shortNames(august15)), 4);
  });

  test('2027 movable feasts', () {
    expect(saint(2027, 3, 15), 'Καθαρά Δευτέρα');
    expect(saint(2027, 4, 24), 'Σάββατο του Λαζάρου');
    expect(saint(2027, 4, 25), 'Κυριακή των Βαΐων');
    expect(saint(2027, 4, 30), 'Μεγάλη Παρασκευή');
    expect(saint(2027, 5, 2), 'Κυριακή του Πάσχα');
    expect(saint(2027, 5, 3), contains('Γεωργίου του Τροπαιοφόρου'));
    expect(saint(2027, 5, 4), contains('Μάρκου'));
    expect(saint(2027, 5, 7), 'Ζωοδόχος Πηγή');
    expect(saint(2027, 5, 9), 'Κυριακή του Θωμά');
    expect(saint(2027, 6, 10), 'Ανάληψη του Κυρίου');
    expect(saint(2027, 6, 20), 'Κυριακή της Πεντηκοστής');
    expect(saint(2027, 6, 21), 'Αγίου Πνεύματος');
    expect(saint(2027, 4, 12), isNot(contains('Πάσχα')));
    expect(saint(2027, 4, 23), isNot(contains('Τροπαιοφόρος')));
  });

  test('who celebrates: fixed, movable and moved name days', () {
    List<String> names(int y, int m, int d) => cal.entryFor(DateTime(y, m, d))!['names'] as List<String>;
    bool feastFirst(int y, int m, int d) => cal.entryFor(DateTime(y, m, d))!['feast_first'] as bool;
    expect(names(2027, 1, 6).take(2), ['Φώτης', 'Φωτεινή']);
    expect(names(2027, 5, 3), contains('Γιώργος')); // moved to Bright Monday
    expect(names(2027, 4, 23), isNot(contains('Γιώργος')));
    expect(names(2026, 4, 23), contains('Γιώργος'));
    expect(names(2027, 3, 20), contains('Θοδωρής')); // 43 days before Pascha, no feast entry of its own
    expect(names(2026, 12, 13), containsAll(['Στράτος', 'Αδάμ'])); // Sunday of the Forefathers
    expect(names(2027, 12, 12), containsAll(['Σπύρος', 'Αδάμ']));
    // Constantine and Helen keep their day when the Ascension falls on it
    expect(saint(2026, 5, 21), 'Ανάληψη του Κυρίου');
    expect(names(2026, 5, 21), containsAll(['Κώστας', 'Ελένη', 'Νεφέλη']));
    expect(feastFirst(2027, 4, 30), isTrue); // Great Friday
    expect(feastFirst(2027, 4, 26), isTrue); // Great Monday
    expect(feastFirst(2027, 5, 2), isTrue); // Pascha
    expect(feastFirst(2027, 4, 24), isFalse); // Lazarus
    expect(feastFirst(2027, 5, 3), isFalse); // St George
    expect(feastFirst(2027, 1, 6), isFalse);
  });

  test('2026 is unchanged', () {
    expect(saint(2026, 4, 4), 'Σάββατο του Λαζάρου');
    expect(saint(2026, 4, 12), 'Κυριακή του Πάσχα');
    expect(saint(2026, 4, 13), 'Δευτέρα του Πάσχα');
    expect(saint(2026, 4, 14), 'Τρίτη του Πάσχα');
    expect(saint(2026, 4, 23), 'Άγιος Γεώργιος ο Τροπαιοφόρος');
    expect(saint(2026, 4, 25), 'Άγιος Μάρκος ο Απόστολος');
  });

  test('transfers and collisions in other years', () {
    expect(saint(2022, 4, 25), contains('Γεωργίου'));
    expect(saint(2022, 4, 26), contains('Μάρκου'));
    expect(saint(2024, 5, 6), contains('Γεωργίου'));
    // 2028: Thomas Sunday falls on 23 April; St George is the major feast.
    expect(saint(2028, 4, 23), contains('Γεώργιος'));
    expect(saint(2028, 2, 29), contains('Κασσιανός'));
  });

  test('every day 2024-2040 has a complete entry with the real date', () {
    for (var d = DateTime(2024); d.year < 2041; d = DateTime(d.year, d.month, d.day + 1)) {
      final e = cal.entryFor(d);
      expect(e, isNotNull, reason: '$d');
      expect(DateTime.parse(e!['date'] as String), d);
      expect(e['display_date'], startsWith('${d.day} '));
      for (final k in ['saint', 'quote', 'translation', 'reference']) {
        expect(e[k], isNotEmpty, reason: '$d $k');
      }
    }
  });

  test('upcoming gives the next occurrence, once each, including covered feasts', () {
    final up = cal.upcoming(DateTime(2026, 12, 26, 15));
    expect(up.map((e) => e['id']).toSet().length, up.length);
    String dateOf(String s) => up.firstWhere((e) => (e['saint'] as String).contains(s))['date'] as String;
    expect(dateOf('Κυριακή του Πάσχα'), '2027-05-02');
    expect(dateOf('Σύναξις της Υπεραγίας'), '2026-12-26');
    expect(dateOf('Στεφάνου του Πρωτομάρτυρος'), '2026-12-27');
    expect(dateOf('Μέγας Βασίλειος'), '2027-01-01');
    expect(dateOf('Χριστοφόρου'), '2027-05-09');
    for (final e in up) {
      expect((e['date'] as String).compareTo('2026-12-26') >= 0, isTrue);
    }
  });
}
