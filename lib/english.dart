import 'greek_search.dart';
import 'latin_search.dart';

const List<String> _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// Turns the Greek days into English ones with the same fields, so that the
/// screens need not know the language. The data (`assets/data/en.json`) is
/// keyed by the Greek text; the ancient text stays as it is.
class English {
  final Map<String, dynamic> saints, references, texts, links;

  English(Map<String, dynamic> data)
      : saints = data['saints'] as Map<String, dynamic>? ?? const {},
        references = data['references'] as Map<String, dynamic>? ?? const {},
        texts = data['texts'] as Map<String, dynamic>? ?? const {},
        links = data['links'] as Map<String, dynamic>? ?? const {};

  Map<String, dynamic> entry(Map<String, dynamic> greek) {
    final date = greek['date'] == null ? null : DateTime.parse(greek['date'] as String);
    return {
      ...greek,
      'greek': greek,
      if (greek['saint'] != null) 'saint': saints[greek['saint']] ?? '',
      if (date != null) 'display_date': '${date.day} ${_months[date.month - 1]}',
      if (greek['names'] != null) 'names': [for (final n in greek['names'] as List) toLatin(n as String)],
      'more': 'etc.',
      'translation': texts[greek['quote']] ?? '',
      if (greek['reference'] != null) 'reference': references[greek['reference']] ?? '',
      'wiki_url': links[greek['saint']] ?? '',
    };
  }

  /// Search in Latin letters or, for visitors with a Greek keyboard, in Greek.
  static List<Map<String, dynamic>> search(List<Map<String, dynamic>> entries, String query) {
    if (!RegExp('[Ͱ-Ͽἀ-῿]').hasMatch(query)) return searchLatin(entries, query);
    final english = {for (final e in entries) e['greek'] as Map<String, dynamic>: e};
    return [for (final e in searchSaints([...english.keys], query)) english[e]!];
  }
}
