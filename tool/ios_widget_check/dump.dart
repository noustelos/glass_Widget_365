// ignore_for_file: avoid_print
// Prints what the app shows for every day of the given years. See run.sh.
import 'dart:convert';
import 'dart:io';

import 'package:orthodoxy_widget_365/church_calendar.dart';

void main(List<String> args) {
  List<dynamic> read(String name) =>
      jsonDecode(File('assets/data/$name.json').readAsStringSync()) as List<dynamic>;
  final calendar = ChurchCalendar(
    fixed: [for (final m in monthAssets) ...read(m)],
    movable: read('movable'),
    names: jsonDecode(File('assets/data/names.json').readAsStringSync()) as Map<String, dynamic>,
  );
  final last = int.parse(args[1]);
  for (var d = DateTime.utc(int.parse(args[0])); d.year <= last; d = d.add(const Duration(days: 1))) {
    final e = calendar.entryFor(DateTime(d.year, d.month, d.day));
    print('${dateKey(d)}|${e?['display_date']}|${e == null ? null : feastTitle(e)}|${namesLead(e) ? e!['saint'] : shortNames(e)}|${e?['quote']}');
  }
}
