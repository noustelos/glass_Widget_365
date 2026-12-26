import 'church_calendar.dart' show shownNames;
import 'greek_search.dart' show titleHasName;

const Map<String, String> _latinLetters = {
  'α': 'a', 'β': 'v', 'γ': 'g', 'δ': 'd', 'ε': 'e', 'ζ': 'z', 'η': 'i', 'θ': 'th', 'ι': 'i', 'κ': 'k', 'λ': 'l', 'μ': 'm',
  'ν': 'n', 'ξ': 'x', 'ο': 'o', 'π': 'p', 'ρ': 'r', 'σ': 's', 'ς': 's', 'τ': 't', 'υ': 'y', 'φ': 'f', 'χ': 'ch', 'ψ': 'ps', 'ω': 'o',
  'ά': 'a', 'έ': 'e', 'ή': 'i', 'ί': 'i', 'ό': 'o', 'ύ': 'y', 'ώ': 'o', 'ϊ': 'i', 'ϋ': 'y', 'ΐ': 'i', 'ΰ': 'y',
};

/// Names whose usual Latin spelling is not the letter-for-letter one.
const Map<String, String> _usual = {'Δαυίδ': 'David', 'Εδουάρδος': 'Edouardos'};

/// A Greek name in Latin letters, as on a Greek passport (ELOT 743):
/// Νίκος, Nikos; Ευαγγελία, Evangelia; Χαράλαμπος, Charalampos.
String toLatin(String greek) => greek.split(' ').map((w) => _usual[w] ?? _word(w)).join(' ');

String _word(String word) {
  final low = word.toLowerCase();
  final out = StringBuffer();
  String at(int i) => i < low.length ? low[i] : '';
  for (var i = 0; i < low.length; i++) {
    final pair = at(i) + at(i + 1);
    String? latin;
    if (pair == 'ου' || pair == 'ού') {
      latin = 'ou';
    } else if (const {'αυ', 'αύ', 'ευ', 'εύ'}.contains(pair)) {
      final voiceless = i + 2 >= low.length || 'θκξπσςτφχψ'.contains(low[i + 2]);
      latin = _latinLetters[low[i]]! + (voiceless ? 'f' : 'v');
    } else if (pair == 'γγ') {
      latin = 'ng';
    } else if (pair == 'γξ') {
      latin = 'nx';
    } else if (pair == 'γχ') {
      latin = 'nch';
    } else if (i == 0 && const {'μπ', 'ντ', 'γκ'}.contains(pair)) {
      latin = const {'μπ': 'b', 'ντ': 'd', 'γκ': 'g'}[pair];
    }
    final upper = word[i] != low[i];
    if (latin != null) {
      i++;
    } else {
      latin = _latinLetters[low[i]] ?? low[i];
    }
    out.write(upper ? latin[0].toUpperCase() + latin.substring(1) : latin);
  }
  return out.toString();
}

/// Spellings that sound the same become the same: Christos, Hristos; Filippos, Philippos.
String _consonants(String text) => text
    .replaceAll('ph', 'f')
    .replaceAll(RegExp('[ck]h'), 'h')
    .replaceAll('ck', 'k')
    .replaceAll(RegExp('[cq]'), 'k')
    .replaceAll('x', 'ks')
    .replaceAll('dh', 'd')
    .replaceAll('mb', 'mp')
    .replaceAll('nd', 'nt')
    .replaceAll('gg', 'ng')
    .replaceAll('gk', 'g')
    .replaceAll('w', 'o');

/// The vowels as they are spoken: ai is e; ei, oi and y are i; ou is one sound (U).
String _vowels(String text) => text
    .replaceAll(RegExp('ou|oo'), 'U')
    .replaceAll('ai', 'e')
    .replaceAll(RegExp('[eo]i|ee|y'), 'i');

/// The spelling without double letters and with one i, to tell Agapi from Agapios.
String _spelling(String latin) => _single(_consonants(latin.toLowerCase()).replaceAll('y', 'i'));

String _single(String text) => text.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);

/// [forms], and each of them again after [change].
Set<String> _also(Set<String> forms, String Function(String) change) => {...forms, ...forms.map(change)};

String _afterVowel(String s) => s.replaceAllMapped(RegExp('([ae])[uf](?![aeiou])'), (m) => '${m[1]}v');

final Map<String, Set<String>> _nameKeys = {};
final Map<String, String> _spellings = {};

/// The sounds of a Greek name, to compare with [_typedKeys].
Set<String> _keysOf(String greek) => _nameKeys[greek] ??= () {
      final latin = toLatin(greek).toLowerCase();
      // Η is also written e: Demetrios, Athena
      final withE = toLatin(greek.toLowerCase().replaceAll(RegExp('[ηή]'), 'ε')).toLowerCase();
      var keys = {_afterVowel(_consonants(latin)), _afterVowel(_consonants(withE))};
      keys = _also(keys, (s) => s.replaceAll('mp', 'b'));
      return {for (final k in _also(keys, _vowels)) _single(k.replaceAll('y', 'i'))};
    }();

/// What a visitor may have meant by [typed]: x is Χ or Ξ, b is Β or ΜΠ, y may be Γ (Yiorgos, Panayiotis).
Set<String> _typedKeys(String typed) {
  var forms = {typed};
  forms = _also(forms, (s) => s.replaceFirst(RegExp('^yi?(?=[aeou])'), 'gi'));
  forms = _also(forms, (s) => s.replaceAll(RegExp('y(?=[aeiou])'), 'g'));
  forms = _also(forms, (s) => s.replaceAll('x', 'h'));
  forms = {for (final f in forms) _consonants(f)};
  forms = _also(forms, (s) => s.replaceAll('b', 'v'));
  forms = _also(forms, _afterVowel);
  forms = _also(forms, (s) => s.replaceAllMapped(RegExp('(^|[^oae])u'), (m) => '${m[1]}i'));
  return {for (final f in _also(forms, _vowels)) _single(f.replaceAll('y', 'i'))};
}

/// English forms of Greek names, for search.
const Map<String, String> _englishForms = {
  'Nicholas Nick Nicolas': 'Νίκος Νικόλαος', 'Nicole Nicoletta': 'Νικολέτα', 'George': 'Γιώργος Γεώργιος', 'John Johnny Yanni': 'Γιάννης Ιωάννης',
  'Joanna Joan Jane': 'Ιωάννα', 'Constantine Gus Dean': 'Κώστας Κωνσταντίνος', 'Demetrius James Jim Jimmy': 'Δημήτρης Δημήτριος', 'Helen Ellen Elaine': 'Ελένη',
  'Basil William Bill': 'Βασίλης Βασίλειος', 'Michael Mike': 'Μιχάλης Μιχαήλ', 'Michaela': 'Μιχαέλα', 'Peter Pete': 'Πέτρος', 'Paul': 'Παύλος', 'Andrew': 'Ανδρέας',
  'Anthony Tony Antony': 'Αντώνης Αντώνιος', 'Athanasius Tom': 'Θανάσης Αθανάσιος', 'Catherine Katherine Kathryn Kate Cathy': 'Κατερίνα Αικατερίνη', 'Mary Marie Miriam': 'Μαρία',
  'Irene Irini': 'Ειρήνη', 'Stephen Steven Steve': 'Στέφανος', 'Stephanie': 'Στεφανία', 'Theodore Ted': 'Θοδωρής Θεόδωρος', 'Thomas Tom': 'Θωμάς', 'Luke Lucas': 'Λουκάς',
  'Matthew': 'Ματθαίος', 'Mark': 'Μάρκος', 'James Jacob': 'Ιάκωβος', 'Joseph Joe': 'Ιωσήφ', 'Philip': 'Φίλιππος', 'Bartholomew Bart': 'Βαρθολομαίος', 'Barnaby': 'Βαρνάβας',
  'Elizabeth Elisabeth Elsa Liz': 'Ελισάβετ', 'Christine Christina': 'Χριστίνα', 'Chris Christ': 'Χρήστος', 'Christopher': 'Χριστόφορος', 'Alexander Alex': 'Αλέξανδρος', 'Alexis Alex': 'Αλέξης',
  'Alexandra Sandra': 'Αλεξάνδρα', 'Anna Ann Anne Hannah': 'Άννα', 'Sophia Sophie': 'Σοφία', 'Zoe': 'Ζωή', 'Eve': 'Εύα', 'Elias Elijah Louis': 'Ηλίας', 'Gregory Greg': 'Γρηγόρης Γρηγόριος',
  'Daniel Dan': 'Δανιήλ', 'Gabriel': 'Γαβριήλ', 'Gabriella Gabrielle': 'Γαβριέλα', 'Raphael': 'Ραφαήλ', 'Raphaela': 'Ραφαέλα', 'Emmanuel Manuel Manny Mike': 'Μανώλης Εμμανουήλ',
  'Evan Angel': 'Βαγγέλης Ευαγγελία Ευάγγελος', 'Angelo Angel': 'Άγγελος', 'Angela Angelica': 'Αγγελική', 'Eugene': 'Ευγένιος', 'Eugenie': 'Ευγενία', 'Eleutherius Terry': 'Λευτέρης Ελευθέριος',
  'Spiro Spyridon': 'Σπύρος Σπυρίδων', 'Harry Harris Charles': 'Χαράλαμπος', 'Stanley Steve': 'Στέλιος Στυλιανός', 'Stella': 'Στυλιανή', 'Telly Aristotle': 'Αριστοτέλης', 'Cyril': 'Κύριλλος', 'Dorothy': 'Δωροθέα',
  'Martha': 'Μάρθα', 'Lazarus': 'Λάζαρος', 'Moses': 'Μωυσής', 'Solomon': 'Σολομών', 'Samuel Sam': 'Σαμουήλ', 'Simon': 'Σίμων', 'Simeon': 'Συμεών', 'Zachary Zachariah': 'Ζαχαρίας', 'Isaiah': 'Ησαΐας',
  'Jeremiah Jeremy': 'Ιερεμίας', 'Jerome': 'Ιερώνυμος', 'Jason': 'Ιάσονας', 'Jonah': 'Ιωνάς', 'Job': 'Ιώβ', 'Joel': 'Ιωήλ', 'Julia Julie': 'Ιουλία', 'Justin': 'Ιουστίνος', 'Hercules': 'Ηρακλής', 'Homer': 'Όμηρος',
  'Socrates': 'Σωκράτης', 'Plato': 'Πλάτων', 'Achilles': 'Αχιλλέας', 'Lucy': 'Λουκία', 'Marcella': 'Μαρκέλλα', 'Margaret': 'Μαργαρίτα', 'Monica': 'Μόνικα', 'Natalie': 'Ναταλία', 'Patrick': 'Πατρίκιος',
  'Rachel': 'Ραχήλ', 'Rebecca': 'Ρεβέκκα', 'Rose': 'Ρόζα Τριανταφυλλιά', 'Sarah': 'Σάρα', 'Susan Suzanne': 'Σουζάνα Σουσάννα', 'Sylvia': 'Σύλβια', 'Timothy Tim': 'Τιμόθεος', 'Titus': 'Τίτος', 'Tryphon': 'Τρύφωνας',
  'Valentine': 'Βαλεντίνος', 'Victor': 'Βίκτωρ', 'Victoria Vicky': 'Βικτωρία', 'Vincent': 'Βικέντιος', 'Virginia': 'Βιργινία', 'Vladimir': 'Βλαδίμηρος', 'Agatha': 'Αγαθή', 'Agnes': 'Αγνή', 'Ambrose': 'Αμβρόσιος',
  'Arthur Aris': 'Άρης', 'Augustine': 'Αυγουστίνος', 'Benedict': 'Βενέδικτος', 'Benjamin Ben': 'Βενιαμίν', 'Blaise': 'Βλάσης', 'Clement': 'Κλήμης', 'Cornelius': 'Κορνήλιος', 'David Dave': 'Δαυίδ', 'Dionysius Dennis': 'Διονύσης Διονύσιος',
  'Edward': 'Εδουάρδος', 'Euthymius Tim': 'Ευθύμης', 'Faith': 'Πίστη', 'Hope': 'Ελπίδα', 'Grace': 'Χάρις', 'Love': 'Αγάπη', 'Germanus Herman': 'Γερμανός', 'Hermione': 'Ερμιόνη', 'Hilary': 'Ιλαρία', 'Hyacinth': 'Υάκινθος', 'Isidore': 'Ισίδωρος',
  'Lawrence Laurence': 'Λαυρέντης', 'Leonard': 'Λεονάρδος', 'Leo': 'Λέων', 'Phoebe': 'Φοίβη', 'Penelope Penny': 'Πηνελόπη', 'Sergius': 'Σέργιος', 'Silvester Sylvester': 'Σίλβεστρος', 'Tatiana': 'Τατιάνα', 'Theresa': 'Θηρεσία',
  'Thecla': 'Θέκλα', 'Veronica': 'Βερόνικα', 'Xenophon': 'Ξενοφών', 'Panagiotis Peter': 'Παναγιώτης', 'Pete Taki': 'Παναγιώτης', 'Cosmas': 'Κοσμάς', 'Damian': 'Δαμιανός', 'Cyrus': 'Κύρος', 'Barbara': 'Βαρβάρα', 'Abraham': 'Αβραάμ', 'Isaac': 'Ισαάκ', 'Adam': 'Αδάμ',
};

final Map<String, List<String>> _formsOf = () {
  final forms = <String, List<String>>{};
  for (final e in _englishForms.entries) {
    for (final greek in e.value.split(' ')) {
      (forms[greek] ??= []).addAll(e.key.toLowerCase().split(' '));
    }
  }
  return forms;
}();

/// Other words for a feast, by its English title.
const Map<String, String> _otherWords = {
  'Great and Holy Monday': 'week', 'Great and Holy Tuesday': 'week', 'Great and Holy Wednesday': 'week', 'Great and Holy Thursday': 'week maundy',
  'Great and Holy Friday': 'week good', 'Great and Holy Saturday': 'week',
  'Holy Pascha': 'easter resurrection', 'The Nativity of Our Lord Jesus Christ': 'christmas', 'The Holy Theophany of Our Lord': 'epiphany lights',
  'The Dormition of the Theotokos': 'assumption virgin panagia', 'The Meeting of the Lord': 'presentation candlemas', 'Clean Monday': 'lent',
  'The Sunday of Pentecost': 'whitsun', 'The Protection of the Theotokos (Greek National Day)': 'ohi oxi', 'The Annunciation of the Theotokos': 'independence virgin panagia',
  'The Nativity of the Theotokos': 'virgin panagia', 'The Entry of the Theotokos into the Temple': 'presentation virgin panagia',
  'Beginning of the Church Year': 'new indiction',
};

/// Whether some word of [greek] sounds as [typed] begins.
bool soundsLike(String greek, String typed) {
  final keys = _typedKeys(typed.trim().toLowerCase());
  return greek.split(' ').any((w) => _keysOf(w).any((k) => keys.any(k.startsWith)));
}

/// English entries whose name day or feast matches what was typed in Latin
/// letters, best match first. Each entry carries its Greek one as `greek`.
List<Map<String, dynamic>> searchLatin(List<Map<String, dynamic>> entries, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return [];
  final keys = _typedKeys(q);
  final words = [for (final w in q.split(RegExp(r'\s+'))) w == 'st' || w == 'st.' ? 'saint' : w];

  final asTyped = _spelling(q);

  /// 3 when [greek] is written as typed, 2 when it sounds the same, 1 when it begins so.
  int same(String greek) {
    final sounds = _keysOf(greek), forms = _formsOf[greek] ?? const [];
    if ((_spellings[greek] ??= _spelling(toLatin(greek))) == asTyped || forms.contains(q)) return 3;
    if (sounds.any(keys.contains)) return 2;
    return sounds.any((s) => keys.any(s.startsWith)) || forms.any((f) => f.startsWith(q)) ? 1 : 0;
  }

  int best(Iterable<String> names) => names.fold(0, (most, n) => same(n) > most ? same(n) : most);

  final scored = <({Map<String, dynamic> entry, int score})>[];
  for (final entry in entries) {
    final greek = entry['greek'] as Map<String, dynamic>;
    final shown = List<String>.from(greek['names'] as List? ?? const []);
    final first = best(shown.take(shownNames));
    final rest = first > 0 ? 0 : best([...shown.skip(shownNames), ...(greek['also'] as String? ?? '').split(' ')]);
    var score = first > 0 ? 2000000 + first * 100000 : rest * 1000000 ~/ 2;
    // The day of the saint of that name comes before the days that only share it
    if (score > 0 && [...shown, ...(greek['also'] as String? ?? '').split(' ')].any((n) => same(n) > 0 && titleHasName(greek['saint'] as String, n))) score += 10000;
    final saint = entry['saint'] as String;
    final title = '$saint ${_otherWords[saint] ?? ''}'.toLowerCase().split(RegExp('[^a-z0-9]+'));
    if (words.every((w) => title.any((t) => t.startsWith(w)))) score += words.every(title.contains) ? 10000 : 3000;
    if ((_otherWords[saint] ?? '').split(' ').contains(q)) score += 3000000; // Easter, Epiphany
    if (score > 0) scored.add((entry: entry, score: score + (entry['priority'] as int? ?? 0) * 2000));
  }
  scored.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    return byScore != 0 ? byScore : (a.entry['date'] as String).compareTo(b.entry['date'] as String);
  });
  return [for (final s in scored) s.entry];
}
