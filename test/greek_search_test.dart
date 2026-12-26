import 'package:flutter_test/flutter_test.dart';
import 'package:orthodoxy_widget_365/church_calendar.dart';
import 'package:orthodoxy_widget_365/greek_search.dart';
import 'church_calendar_test.dart' show loadCalendar;

void main() {
  final entries = loadCalendar().upcoming(DateTime(2027, 1, 1));
  List<String> dates(String q) =>
      [for (final e in searchSaints(entries, q)) (e['date'] as String).substring(5)];

  test('common names find their name day first', () {
    const expected = {
      'Γιώργος': '05-03', 'Γιάννης': '01-07', 'Κώστας': '05-21', 'Κωνσταντίνος': '05-21',
      'Δημήτρης': '10-26', 'Δημήτριος': '10-26', 'Νίκος': '12-06', 'Παναγιώτης': '08-15',
      'Βασίλης': '01-01', 'Μανώλης': '12-26', 'Μιχάλης': '11-08', 'Θανάσης': '01-18',
      'Ελένη': '05-21', 'Έλενα': '05-21', 'Κατερίνα': '11-25', 'Ανδρέας': '11-30',
      'Σπύρος': '12-12', 'Στέλιος': '11-26', 'Χρήστος': '12-25', 'Πέτρος': '06-29',
      'Παύλος': '06-29', 'Στέφανος': '12-27', 'Ελευθέριος': '12-15', 'Λευτέρης': '12-15',
      'Νεκτάριος': '11-09', 'Φανούρης': '08-27', 'Μαρίνα': '07-17', 'Ειρήνη': '05-05',
      'Σοφία': '09-17', 'Ευαγγελία': '03-25', 'Αντώνης': '01-17',
    };
    final wrong = <String, List<String>>{
      for (final e in expected.entries)
        if (dates(e.key).isEmpty || dates(e.key).first != e.value) e.key: dates(e.key).take(4).toList(),
    };
    expect(wrong, isEmpty);
  });

  test('names shared by several feasts are all found', () {
    expect(dates('Μαρία'), containsAll(['03-25', '08-15', '09-08', '04-01', '07-22']));
    expect(dates('Άννα'), containsAll(['07-25', '09-09', '12-09']));
    expect(dates('Παρασκευή'), contains('07-26'));
    expect(dates('Κυριακή'), contains('07-07'));
  });

  test('movable feasts, partial typing, accents and case', () {
    expect(dates('πασχα').first, '05-02');
    expect(dates('Πεντηκοστή').first, '06-20');
    expect(dates('Δημη').first, '10-26');
    expect(dates('ΧΡΙΣΤΟΦΟΡΟΣ'), contains('05-09'));
  });

  test('no match and blank queries give nothing', () {
    expect(dates('ξψζ'), isEmpty);
    expect(dates('   '), isEmpty);
  });

  test('normalizes polytonic text', () {
    expect(normalizeGreek('Ἁγίας Ἄννης'), 'ΑΓΙΑΣ ΑΝΝΗΣ');
    expect(normalizeGreek('τὸν Θεὸν τῇ καρδίᾳ'), 'ΤΟΝ ΘΕΟΝ ΤΗ ΚΑΡΔΙΑ');
    expect(monthAssets.length, 12);
  });
}
