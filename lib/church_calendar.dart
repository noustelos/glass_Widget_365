/// Month data files in `assets/data/`, January first.
const List<String> monthAssets = [
  'january', 'february', 'march', 'april', 'may', 'june',
  'july', 'august', 'september', 'october', 'november', 'december',
];

const List<String> _monthsGenitive = [
  'Ιανουαρίου', 'Φεβρουαρίου', 'Μαρτίου', 'Απριλίου', 'Μαΐου', 'Ιουνίου',
  'Ιουλίου', 'Αυγούστου', 'Σεπτεμβρίου', 'Οκτωβρίου', 'Νοεμβρίου', 'Δεκεμβρίου',
];

/// Orthodox Easter Sunday in the Gregorian calendar (Meeus' Julian algorithm).
/// The 13-day Julian offset holds for 1900-2099.
DateTime orthodoxPascha(int year) {
  final int d = (19 * (year % 19) + 15) % 30;
  final int e = (2 * (year % 4) + 4 * (year % 7) - d + 34) % 7;
  final int n = d + e + 114;
  return DateTime(year, n ~/ 31, n % 31 + 1 + 13);
}

String dateKey(DateTime d) => '${d.year}-${_monthDay(d)}';

String _monthDay(DateTime d) =>
    '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The most names of a day the card shows; the rest are in the panel.
const int shownNames = 4;
const int shownLength = 40;

/// The first names of a day, which a search ranks above the others.
const int mainNames = 3;

/// The letters that fit in one line of the card.
const int oneLine = 24;

/// Who has a name day on the day of [entry], those of the main saints first.
List<String> namesOf(Map<String, dynamic>? entry) => List<String>.from(entry?['names'] as List? ?? const []);

/// The names as the card shows them: up to [shownNames], as many as fit in [length]
/// letters but at least two. The owner wants no «κ.ά.»: the card says how many more there are.
String shortNames(Map<String, dynamic>? entry, {int length = shownLength}) {
  final names = namesOf(entry);
  String first(int n) => names.take(n).join(', ');
  var n = shownNames;
  while (n > 2 && first(n).length > length) {
    n--;
  }
  return first(n);
}

/// How many names of the day are not among [shown].
int namesLeft(Map<String, dynamic>? entry, String shown) =>
    shown.isEmpty ? 0 : namesOf(entry).length - shown.split(', ').length;

/// Names too long for one large line, broken after the comma nearest their middle.
String inTwoLines(String names) {
  if (names.length <= oneLine) return names;
  final commas = [for (var i = 0; i < names.length; i++) if (names[i] == ',') i];
  if (commas.isEmpty) return names;
  final middle = commas.reduce((a, b) => (2 * a - names.length).abs() <= (2 * b - names.length).abs() ? a : b);
  return '${names.substring(0, middle + 1)}\n${names.substring(middle + 2)}';
}

/// Whether the names are the large text and the feast the small one.
bool namesLead(Map<String, dynamic>? entry) => namesOf(entry).isNotEmpty && entry?['feast_first'] != true;

/// The large text of a day: who celebrates or, on days without a name day and
/// the great days of the Easter cycle, the feast.
String feastTitle(Map<String, dynamic> entry, {int length = shownLength}) => namesLead(entry) ? shortNames(entry, length: length) : entry['saint'] as String;

/// Combines the fixed feasts (one per day, stored year ignored) with the
/// movable ones, which are placed relative to each year's Pascha.
class ChurchCalendar {
  final Map<String, Map<String, dynamic>> _fixed;
  final List<Map<String, dynamic>> _movable;
  final Map<String, dynamic> _fixedNames;
  final List<dynamic> _movableNames;
  final Map<int, Map<String, List<Map<String, dynamic>>>> _namesByYear = {};

  ChurchCalendar({required List<dynamic> fixed, required List<dynamic> movable, Map<String, dynamic> names = const {}})
      : _fixed = {
          for (final e in fixed)
            (e['date'] as String).substring(5): Map<String, dynamic>.from(e as Map),
        },
        _movable = [for (final e in movable) Map<String, dynamic>.from(e as Map)],
        _fixedNames = names['fixed'] as Map<String, dynamic>? ?? const {},
        _movableNames = names['movable'] as List<dynamic>? ?? const [];

  /// The feast shown for [date]: a movable feast wins over the fixed one, and
  /// between two movable feasts the higher priority wins.
  Map<String, dynamic>? entryFor(DateTime date) {
    final String key = dateKey(date);
    Map<String, dynamic>? best;
    for (final e in _movable) {
      final placed = _place(e, date.year);
      if (placed['date'] != key) continue;
      if (best == null || _priority(placed) > _priority(best)) best = placed;
    }
    if (best != null) return _named(best, date);
    // 29 February has no entry of its own; St Cassian is kept with the 28th.
    final fixed = _fixed[_monthDay(date)] ?? (_monthDay(date) == '02-29' ? _fixed['02-28'] : null);
    return fixed == null ? null : _named(_dated(fixed, date), date);
  }

  /// Adds who has a name day on [date]: `names` (the ones shown, commonest
  /// first) and `also` (other forms and rarer names, for search only).
  /// `feast_first` is set on the days of the Easter cycle that are no name day
  /// of their own (Great Friday) or are above one (Pascha): the feast leads there.
  Map<String, dynamic> _named(Map<String, dynamic> entry, DateTime date) {
    final String key = dateKey(date);
    final movable = _movableNamesIn(date.year)[key] ?? const [];
    final blocks = [if (_fixedNames[_monthDay(date)] case final Map<String, dynamic> fixed) fixed, ...movable]
      ..sort((a, b) => (b['rank'] as int).compareTo(a['rank'] as int));
    return {
      ...entry,
      'names': <String>{for (final b in blocks) ...List<String>.from(b['names'] as List)}.toList(),
      'also': blocks.map((b) => b['also']).join(' '),
      'feast_first': entry['pascha_offset'] != null &&
          (_priority(entry) >= 100 || movable.every((b) => (b['names'] as List).isEmpty)),
    };
  }

  /// The movable name days of [year] by date, worked out once: [upcoming] asks for them hundreds of times.
  Map<String, List<Map<String, dynamic>>> _movableNamesIn(int year) => _namesByYear.putIfAbsent(year, () {
        final Map<String, List<Map<String, dynamic>>> days = {};
        for (final n in _movableNames) {
          days.putIfAbsent(dateKey(_placeOf(n as Map<String, dynamic>, year)), () => []).add(n);
        }
        return days;
      });

  /// Every feast once, at its next occurrence on or after [from]. Fixed feasts
  /// covered by a movable one are included, so search can still find them.
  List<Map<String, dynamic>> upcoming(DateTime from) {
    final String today = dateKey(from);
    Map<String, dynamic> next(Map<String, dynamic> Function(int year) at) {
      final thisYear = at(from.year);
      return (thisYear['date'] as String).compareTo(today) >= 0 ? thisYear : at(from.year + 1);
    }

    return [
      for (final e in _fixed.entries)
        next((y) => _dated(e.value, DateTime.parse('$y-${e.key}'))),
      for (final e in _movable) next((y) => _place(e, y)),
    ].map((e) => _named(e, DateTime.parse(e['date'] as String))).toList()..sort((a, b) => (a['date'] as String).compareTo(b['date'] as String));
  }

  static int _priority(Map<String, dynamic> e) => e['priority'] as int? ?? 0;

  static Map<String, dynamic> _dated(Map<String, dynamic> e, DateTime d) => {
        ...e,
        'date': dateKey(d),
        'display_date': '${d.day} ${_monthsGenitive[d.month - 1]}',
      };

  static Map<String, dynamic> _place(Map<String, dynamic> e, int year) {
    final DateTime date = _placeOf(e, year);
    final bool moved = e['fixed_date'] != null && _monthDay(date) != e['fixed_date'];
    return _dated(moved ? {...e, 'saint': e['transferred_saint']} : e, date);
  }

  /// The day a movable feast or name day falls on in [year].
  static DateTime _placeOf(Map<String, dynamic> e, int year) {
    final DateTime pascha = orthodoxPascha(year);
    DateTime offset(int days) => DateTime(pascha.year, pascha.month, pascha.day + days);

    if (e['sunday_from'] case final String from) {
      final DateTime day = DateTime.parse('$year-$from');
      return DateTime(day.year, day.month, day.day + (7 - day.weekday) % 7);
    }
    final String? fixedDate = e['fixed_date'] as String?;
    if (fixedDate == null) return offset(e['pascha_offset'] as int);
    if (pascha.isBefore(DateTime.parse('$year-${e['transfer_from']}'))) return DateTime.parse('$year-$fixedDate');
    return offset(e['transfer_offset'] as int);
  }
}
