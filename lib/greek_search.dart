import 'church_calendar.dart' show shownNames;

const Map<String, String> _baseLetters = {
  'α': 'άὰᾶἀἁἂἃἄἅἆἇᾳᾴᾲᾷᾀᾁᾄᾅ',
  'ε': 'έὲἐἑἒἓἔἕ',
  'η': 'ήὴῆἠἡἢἣἤἥἦἧῃῄῂῇᾐᾑᾔᾕᾖᾗ',
  'ι': 'ίὶῖϊΐῒῗἰἱἲἳἴἵἶἷ',
  'ο': 'όὸὀὁὂὃὄὅ',
  'υ': 'ύὺῦϋΰῢῧὐὑὒὓὔὕὖὗ',
  'ω': 'ώὼῶὠὡὢὣὤὥὦὧῳῴῲῷᾠᾡᾤᾥᾦᾧ',
  'ρ': 'ῤῥ',
};

final Map<int, String> _accented = {
  for (final e in _baseLetters.entries)
    for (final rune in e.value.runes) rune: e.key,
};

/// Uppercase Greek without accents or breathings; all matching uses this form.
String normalizeGreek(String text) => text
    .toLowerCase()
    .runes
    .map((r) => _accented[r] ?? String.fromCharCode(r))
    .join()
    .toUpperCase();

/// What a name should look for in a feast title: the formal name (any case
/// ending), or a phrase for names whose feast is not titled after a saint.
const Map<String, List<String>> _nicknames = {
  'ΓΕΩΡΓΙΟΣ': ['ΓΙΩΡΓΟΣ', 'ΓΙΩΡΓΗΣ', 'ΓΕΩΡΓΙΑ'],
  'ΙΩΑΝΝΗΣ': ['ΓΙΑΝΝΗΣ', 'ΙΩΑΝΝΑ', 'ΓΙΑΝΝΑ'],
  'ΚΩΝΣΤΑΝΤΙΝΟΣ': ['ΚΩΣΤΑΣ', 'ΚΩΣΤΗΣ', 'ΝΤΙΝΟΣ', 'ΚΩΝΣΤΑΝΤΙΝΑ', 'ΝΤΙΝΑ'],
  'ΔΗΜΗΤΡΙΟΣ': ['ΔΗΜΗΤΡΗΣ', 'ΜΙΜΗΣ', 'ΔΗΜΗΤΡΑ'],
  'ΝΙΚΟΛΑΟΣ': ['ΝΙΚΟΣ', 'ΝΙΚΟΛΑΣ', 'ΝΙΚΟΛΕΤΑ'],
  'ΒΑΣΙΛΕΙΟΣ': ['ΒΑΣΙΛΗΣ', 'ΒΑΣΙΛΙΚΗ'],
  'ΜΙΧΑΗΛ': ['ΜΙΧΑΛΗΣ'],
  'ΑΘΑΝΑΣΙΟΣ': ['ΘΑΝΑΣΗΣ', 'ΘΑΝΟΣ', 'ΑΘΑΝΑΣΙΑ'],
  'ΕΛΕΝΗ': ['ΛΕΝΑ', 'ΕΛΕΝΑ', 'ΛΕΝΙΩ'],
  'ΑΙΚΑΤΕΡΙΝΗ': ['ΚΑΤΕΡΙΝΑ', 'ΚΑΙΤΗ'],
  'ΣΠΥΡΙΔΩΝ': ['ΣΠΥΡΟΣ', 'ΣΠΥΡΙΔΟΥΛΑ'],
  'ΣΤΥΛΙΑΝΟΣ': ['ΣΤΕΛΙΟΣ', 'ΣΤΕΛΛΑ', 'ΣΤΥΛΙΑΝΗ'],
  'ΕΛΕΥΘΕΡΙΟΣ': ['ΛΕΥΤΕΡΗΣ', 'ΕΛΕΥΘΕΡΙΑ'],
  'ΦΑΝΟΥΡΙΟΣ': ['ΦΑΝΟΥΡΗΣ'],
  'ΑΝΤΩΝΙΟΣ': ['ΑΝΤΩΝΗΣ', 'ΑΝΤΩΝΙΑ'],
  'ΧΑΡΑΛΑΜΠΟΣ': ['ΧΑΡΗΣ', 'ΜΠΑΜΠΗΣ'],
  'ΠΑΝΤΕΛΕΗΜΩΝ': ['ΠΑΝΤΕΛΗΣ'],
  'ΕΥΣΤΑΘΙΟΣ': ['ΣΤΑΘΗΣ'],
  'ΘΕΟΔΩΡΟΣ': ['ΘΟΔΩΡΗΣ'],
};

const Map<String, List<String>> _phrases = {
  'ΘΕΟΤΟΚΟΥ': ['ΜΑΡΙΑ', 'ΜΑΙΡΗ', 'ΜΑΡΙΩ', 'ΜΑΡΙΤΣΑ', 'ΜΑΡΟΥΛΑ', 'ΠΑΝΑΓΙΑ', 'ΔΕΣΠΟΙΝΑ'],
  'ΚΟΙΜΗΣΙΣ ΤΗΣ ΥΠΕΡΑΓΙΑΣ ΘΕΟΤΟΚΟΥ': ['ΠΑΝΑΓΙΩΤΗΣ', 'ΠΑΝΟΣ', 'ΠΑΝΑΓΙΩΤΑ'],
  'ΣΥΝΑΞΙΣ ΤΗΣ ΥΠΕΡΑΓΙΑΣ ΘΕΟΤΟΚΟΥ': ['ΕΜΜΑΝΟΥΗΛ', 'ΜΑΝΩΛΗΣ', 'ΜΑΝΟΣ', 'ΕΜΜΑΝΟΥΕΛΑ'],
  'ΕΥΑΓΓΕΛΙΣΜΟΣ': ['ΕΥΑΓΓΕΛΙΑ', 'ΕΥΑΓΓΕΛΟΣ', 'ΒΑΓΓΕΛΗΣ'],
  'ΓΕΝΝΗΣΙΣ ΤΟΥ ΚΥΡΙΟΥ': ['ΧΡΗΣΤΟΣ', 'ΧΡΙΣΤΟΣ', 'ΧΡΙΣΤΙΝΑ', 'ΧΡΙΣΤΟΥΓΕΝΝΑ'],
  'ΘΕΟΦΑΝΕΙΑ': ['ΦΩΤΗΣ', 'ΦΩΤΕΙΝΗ', 'ΘΕΟΦΑΝΗΣ', 'ΦΑΝΗΣ', 'ΦΩΤΑ'],
  'ΚΥΡΙΑΚΗ ΤΟΥ ΠΑΣΧΑ': ['ΑΝΑΣΤΑΣΙΟΣ', 'ΤΑΣΟΣ', 'ΛΑΜΠΡΟΣ'],
};

// Longest first, so that the whole ending is removed.
const List<String> _endings = [
  'ΩΝΟΣ', 'ΟΝΟΣ', 'ΕΩΣ', 'ΟΥΣ', 'ΑΣ', 'ΗΣ', 'ΕΣ', 'ΟΣ', 'ΟΥ', 'ΩΝ', 'ΩΣ', 'ΟΙ', 'Α', 'Η', 'Ο', 'Ω',
];

String? _stem(String word) {
  for (final ending in _endings) {
    if (word.endsWith(ending) && word.length - ending.length >= 3) {
      return word.substring(0, word.length - ending.length);
    }
  }
  return null;
}

/// Whether [title] has [name] as a word in any case (ΔΗΜΗΤΡΙΟΣ ~ ΔΗΜΗΤΡΙΟΥ).
bool _hasName(String title, String name) {
  final String? stem = _stem(name);
  return title.split(RegExp(r'[^Α-Ω]+')).any((word) =>
      word == name ||
      (stem != null &&
          word.startsWith(stem) &&
          (word.length == stem.length || _endings.contains(word.substring(stem.length)))));
}

/// The same for a title and a name as they are written.
bool titleHasName(String title, String name) => _hasName(normalizeGreek(title), normalizeGreek(name));

/// Entries whose name day or feast matches [query], best match first.
List<Map<String, dynamic>> searchSaints(List<Map<String, dynamic>> entries, String query) {
  final String q = normalizeGreek(query).trim();
  if (q.isEmpty) return [];

  bool typed(List<String> names) => names.any((n) => n.startsWith(q));
  final names = [
    for (final e in _nicknames.entries)
      if (e.key.startsWith(q) || typed(e.value)) e.key,
  ];
  final phrases = [
    for (final e in _phrases.entries)
      if (typed(e.value)) e.key,
  ];

  /// 2 for a name day shown first on its day, 1 for any other name of the day.
  int nameDay(Map<String, dynamic> entry) {
    bool starts(Iterable<String> names) => names.any((n) => normalizeGreek(n).startsWith(q));
    final shown = List<String>.from(entry['names'] as List? ?? const []);
    if (starts(shown.take(shownNames))) return 2;
    return starts(shown) || starts((entry['also'] as String? ?? '').split(' ')) ? 1 : 0;
  }

  final scored = <({Map<String, dynamic> entry, int score})>[];
  for (final entry in entries) {
    final String title = normalizeGreek(entry['saint'] as String);
    int score = nameDay(entry) * 1000000;
    if (names.any((n) => _hasName(title, n)) || phrases.any(title.contains)) score += 10000;
    if (_hasName(title, q)) score += 10000;
    if (title.contains(q)) score += title.startsWith(q) ? 3000 : 1000;
    if (score == 0) continue;
    scored.add((entry: entry, score: score + (entry['priority'] as int? ?? 0) * 2000));
  }
  // Equal scores keep calendar order (List.sort alone is not stable).
  scored.sort((a, b) {
    final int byScore = b.score.compareTo(a.score);
    return byScore != 0 ? byScore : (a.entry['date'] as String).compareTo(b.entry['date'] as String);
  });
  return [for (final s in scored) s.entry];
}
