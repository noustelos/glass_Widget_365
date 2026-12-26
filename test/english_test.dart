import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodoxy_widget_365/church_calendar.dart';
import 'package:orthodoxy_widget_365/english.dart';
import 'package:orthodoxy_widget_365/latin_search.dart';
import 'package:orthodoxy_widget_365/places.dart';
import 'package:orthodoxy_widget_365/words.dart';
import 'church_calendar_test.dart' show loadCalendar;

void main() {
  dynamic data(String name) => json.decode(File('assets/data/$name.json').readAsStringSync());
  final english = English(data('en') as Map<String, dynamic>);
  final days = [for (final e in loadCalendar().upcoming(DateTime(2027, 1, 1))) english.entry(e)];
  List<String> dates(String q) => [for (final e in English.search(days, q)) (e['date'] as String).substring(5)];
  final greekLetters = RegExp('[Ͱ-Ͽἀ-῿]');

  test('names in Latin letters', () {
    const expected = {
      'Νίκος': 'Nikos', 'Ευαγγελία': 'Evangelia', 'Ευτυχία': 'Eftychia', 'Χαράλαμπος': 'Charalampos', 'Αύγουστος': 'Avgoustos',
      'Παναγιώτης': 'Panagiotis', 'Βάιος': 'Vaios', 'Παΐσιος': 'Paisios', 'Λουκάς': 'Loukas', 'Μπάμπης': 'Bampis', 'Ντίνα': 'Dina',
      'Άγγελος': 'Angelos', 'Ξένια': 'Xenia', 'Δαυίδ': 'David', 'Ψυχή': 'Psychi', 'Θανάσης': 'Thanasis', 'Ευψύχιος': 'Efpsychios',
    };
    expect({for (final n in expected.keys) n: toLatin(n)}, expected);
  });

  test('every day of three years is English, except the ancient text', () {
    final calendar = loadCalendar();
    final missing = <String>{};
    for (var d = DateTime(2026, 1, 1); d.year < 2029; d = DateTime(d.year, d.month, d.day + 1)) {
      final e = english.entry(calendar.entryFor(d)!);
      for (final field in ['saint', 'reference', 'display_date']) {
        final text = e[field] as String;
        if (text.isEmpty || greekLetters.hasMatch(text)) missing.add('$field of ${dateKey(d)}: $text');
      }
      for (final n in e['names'] as List) {
        if (!RegExp(r'^[A-Z][a-z]+$').hasMatch(n as String)) missing.add('name of ${dateKey(d)}: $n');
      }
      expect(e['quote'], calendar.entryFor(d)!['quote']);
    }
    for (final q in data('extra_quotes') as List) {
      if ((english.entry(Map<String, dynamic>.from(q as Map))['reference'] ?? '') == '') missing.add('reference ${q['reference']}');
    }
    expect(missing, isEmpty);
  });

  test('every text has its English, and no English is left without its text', () {
    final calendar = loadCalendar();
    final quotes = {
      for (final e in calendar.upcoming(DateTime(2027, 1, 1))) (e['quote'] as String),
      for (var d = DateTime(2024); d.year < 2031; d = DateTime(d.year, d.month, d.day + 1)) calendar.entryFor(d)!['quote'] as String,
      for (final q in data('extra_quotes') as List) q['quote'] as String,
    };
    expect(quotes.difference(english.texts.keys.toSet()), isEmpty);
    // A fixed day that always gives way to a movable feast may still have a text of its own.
    final all = {...quotes, for (final f in Directory('assets/data').listSync().whereType<File>()) if (!RegExp('(en|names).json').hasMatch(f.path)) for (final e in json.decode(f.readAsStringSync()) as List) e['quote'] as String};
    expect(english.texts.keys.toSet().difference(all), isEmpty);
    for (final t in english.texts.values) {
      expect(greekLetters.hasMatch(t as String), isFalse, reason: t);
      expect(RegExp(r'^[A-Z“].*[.!?]$').hasMatch(t), isTrue, reason: t);
    }
    // Where each comes from, for whoever checks them.
    final sources = json.decode(File('tool/english_text_sources.json').readAsStringSync()) as Map<String, dynamic>;
    expect(sources.keys.toSet(), english.texts.keys.toSet());
  });

  test('links open the English Wikipedia, and none belongs to a title we no longer have', () {
    final titles = {
      for (var year = 2024; year < 2031; year++) for (final e in loadCalendar().upcoming(DateTime(year))) e['saint'] as String,
    };
    for (final link in english.links.entries) {
      expect(english.saints.keys, contains(link.key));
      expect(Uri.parse(link.value as String).toString(), startsWith('https://en.wikipedia.org/wiki/'), reason: link.key);
    }
    expect(titles.difference(english.saints.keys.toSet()), isEmpty);
    String link(DateTime d) => english.entry(loadCalendar().entryFor(d)!)['wiki_url'] as String;
    expect(link(DateTime(2027, 12, 6)), endsWith('/Saint_Nicholas'));
    // 2024: St George on Bright Monday
    expect(link(DateTime(2024, 5, 6)), endsWith('/Saint_George'));
    // Our Theodora (5 April) is not the one of 29 August, the only one with an English article
    expect(link(DateTime(2027, 4, 5)), isEmpty);
  });

  test('a name is found however it is spelled', () {
    const expected = {
      '12-06': ['nikos', 'Nikolaos', 'Nicholas', 'NICK', 'Nicolas', 'Νίκος', 'νικολαος'],
      '05-03': ['giorgos', 'Yiorgos', 'Yorgos', 'George', 'Georgios', 'Georgia', 'Γιώργος'],
      '01-07': ['Giannis', 'Yiannis', 'Yannis', 'John', 'Ioannis', 'Ioanna'],
      '10-26': ['dimitris', 'Dimitrios', 'Demetrios', 'Demetrius', 'Dhimitris', 'Dimitra', 'Demetra'],
      '05-21': ['Kostas', 'Costas', 'Konstantinos', 'Constantinos', 'Constantine', 'Eleni', 'Helen', 'Elena'],
      '12-25': ['Christos', 'Hristos', 'Xristos', 'Christina', 'Christmas'],
      '11-25': ['Katerina', 'Caterina', 'Ekaterini', 'Aikaterini', 'Catherine', 'Katherine'],
      '11-08': ['Michalis', 'Mihalis', 'Mixalis', 'Michael', 'Angelos', 'Aggelos'],
      '08-15': ['Maria', 'Mary', 'Panagiotis', 'Panayiotis', 'Dormition', 'Assumption'],
      '01-01': ['Vasilis', 'Vassilis', 'Basilis', 'Basil', 'Vasiliki', 'Bill', 'saint basil'],
      '02-10': ['Charalampos', 'Haralambos', 'Babis', 'Bampis'],
      '03-25': ['Evangelia', 'Evaggelia', 'Vangelis', 'Vaggelis', 'Evangelos', 'Annunciation'],
      '01-06': ['Fotis', 'Photis', 'Fotini', 'Foteini', 'Photini', 'Epiphany', 'Theophany'],
      '01-18': ['Thanasis', 'Athanasios', 'Athanasius'], '12-12': ['Spyros', 'Spiros', 'Spyridon', 'Spiridoula'],
      '05-02': ['Tasos', 'Anastasia', 'Lampros', 'Lambros', 'Easter', 'Pascha', 'holy pascha'],
      '09-08': ['Despina', 'Despoina'], '07-25': ['Anna', 'Ann'],
      '11-30': ['Andreas', 'Andrew'], '01-17': ['Antonis', 'Andonis', 'Anthony'], '05-05': ['Irini', 'Eirini', 'Irene'],
      '12-15': ['Lefteris', 'Eleftherios', 'Eleftheria'], '12-04': ['Varvara', 'Barbara'], '09-17': ['Sofia', 'Sophia', 'Elpida'],
      '11-09': ['Nektarios', 'Nectarios'], '08-27': ['Fanouris', 'Phanourios'], '04-30': ['Good Friday', 'Great Friday'],
      '08-30': ['Alexandros', 'Alexander'], '12-24': ['Evgenia', 'Eugenia'], '01-20': ['Efthymis', 'Euthymius', 'Efthimios'],
    };
    final wrong = <String, List<String>>{
      for (final e in expected.entries)
        for (final q in e.value)
          if (dates(q).isEmpty || dates(q).first != e.key) '$q (${e.key})': dates(q).take(4).toList(),
    };
    expect(wrong, isEmpty);
  });

  test('every name of the year is found by its own spelling, and nonsense is not', () {
    final lost = <String>{
      for (final e in days)
        for (final n in [...(e['greek'] as Map)['names'] as List, ...'${(e['greek'] as Map)['also']}'.split(' ')])
          if (n != '' && !dates(toLatin(n as String)).contains((e['date'] as String).substring(5))) '$n ${toLatin(n)}',
    };
    expect(lost, isEmpty);
    expect(dates('qwzzt'), isEmpty);
    expect(dates('  '), isEmpty);
  });

  test('places in English', () {
    List<String> found(String q) => [for (final p in Place.search(q, english: true)) p.english];
    expect(placesInEnglish.first.english, 'Athens');
    expect(placesInEnglish, hasLength(places.length));
    for (final p in placesInEnglish) {
      expect(p.english, matches(RegExp(r'^[A-Z][A-Za-z ]+$')));
    }
    expect(found('Corfu'), ['Corfu']);
    expect(found('kerkyra'), ['Corfu']);
    expect(found('Crete'), containsAll(['Heraklion', 'Chania', 'Rethymno', 'Sitia', 'Agios Nikolaos']));
    expect(found('Mytilene'), ['Lesbos']);
    expect(found('Κέρκυρα'), ['Corfu']);
    expect(found(''), hasLength(places.length));
  });

  test('English only when the address asks for it', () {
    expect(Words.of(Uri.parse('https://x.dev/?lang=en')).isEnglish, isTrue);
    expect(Words.of(Uri.parse('https://x.dev/')).isEnglish, isFalse);
    expect(Words.of(Uri.parse('https://x.dev/?lang=el')).isEnglish, isFalse);
  });
}
