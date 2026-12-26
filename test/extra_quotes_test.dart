import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// The texts behind the random-quote button.
void main() {
  final entries = (jsonDecode(File('assets/data/extra_quotes.json').readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();

  test('every random quote is complete and appears once', () {
    for (final e in entries) {
      for (final key in ['quote', 'translation', 'reference']) {
        expect((e[key] as String).trim(), isNotEmpty, reason: '$e');
      }
      expect(e['quote'], matches(RegExp(r'[.;!]$')), reason: 'final stop: ${e['quote']}');
    }
    expect(entries.map((e) => e['quote']).toSet(), hasLength(entries.length));
  });

  test('random quotes are polytonic, with a proper apostrophe', () {
    for (final e in entries) {
      final quote = e['quote'] as String;
      expect(quote, matches(RegExp('[\u1F00-\u1FFF]')), reason: quote);
      expect(quote, isNot(matches(RegExp("['\u1FBD\u1FBF\u0384]"))), reason: quote);
    }
  });
}
