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

/// Combines the fixed feasts (one per day, stored year ignored) with the
/// movable ones, which are placed relative to each year's Pascha.
class ChurchCalendar {
  final Map<String, Map<String, dynamic>> _fixed;
  final List<Map<String, dynamic>> _movable;

  ChurchCalendar({required List<dynamic> fixed, required List<dynamic> movable})
      : _fixed = {
          for (final e in fixed)
            (e['date'] as String).substring(5): Map<String, dynamic>.from(e as Map),
        },
        _movable = [for (final e in movable) Map<String, dynamic>.from(e as Map)];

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
    if (best != null) return best;
    // 29 February has no entry of its own; St Cassian is kept with the 28th.
    final fixed = _fixed[_monthDay(date)] ?? (_monthDay(date) == '02-29' ? _fixed['02-28'] : null);
    return fixed == null ? null : _dated(fixed, date);
  }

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
    ]..sort((a, b) => (a['date'] as String).compareTo(b['date'] as String));
  }

  static int _priority(Map<String, dynamic> e) => e['priority'] as int? ?? 0;

  static Map<String, dynamic> _dated(Map<String, dynamic> e, DateTime d) => {
        ...e,
        'date': dateKey(d),
        'display_date': '${d.day} ${_monthsGenitive[d.month - 1]}',
      };

  static Map<String, dynamic> _place(Map<String, dynamic> e, int year) {
    final DateTime pascha = orthodoxPascha(year);
    DateTime offset(int days) => DateTime(pascha.year, pascha.month, pascha.day + days);

    final String? fixedDate = e['fixed_date'] as String?;
    if (fixedDate == null) return _dated(e, offset(e['pascha_offset'] as int));
    if (pascha.isBefore(DateTime.parse('$year-${e['transfer_from']}'))) {
      return _dated(e, DateTime.parse('$year-$fixedDate'));
    }
    return _dated({...e, 'saint': e['transferred_saint']}, offset(e['transfer_offset'] as int));
  }
}
