import 'package:flutter/material.dart';

/// Reads a typed date, day first: 8/4/2029, 08.04.2029, 8-4-29.
DateTime? parseTypedDate(String text) {
  final match = RegExp(r'^\s*(\d{1,2})[\s./,-]+(\d{1,2})[\s./,-]+(\d{4}|\d{2})\s*$').firstMatch(text);
  if (match == null) return null;
  final day = int.parse(match[1]!), month = int.parse(match[2]!);
  var year = int.parse(match[3]!);
  if (year < 100) year += 2000;
  final date = DateTime(year, month, day);
  return date.month == month && date.day == day ? date : null; // no 31 April
}

/// The calendar, with a pencil for typing the date instead. Flutter's own dialog
/// sends Enter to its «Cancel» button; here Enter accepts the date.
class DateDialog extends StatefulWidget {
  final DateTime initialDate, firstDate, lastDate;
  const DateDialog({super.key, required this.initialDate, required this.firstDate, required this.lastDate});
  @override
  State<DateDialog> createState() => _DateDialogState();
}

class _DateDialogState extends State<DateDialog> {
  late DateTime _date = DateUtils.dateOnly(widget.initialDate);
  final TextEditingController _typed = TextEditingController();
  bool _typing = false;
  String? _error;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  bool _inRange(DateTime date) => !date.isBefore(widget.firstDate) && !date.isAfter(widget.lastDate);

  void _toggle() => setState(() {
        _typing = !_typing;
        _error = null;
        _typed.text = MaterialLocalizations.of(context).formatCompactDate(_date);
        _typed.selection = TextSelection(baseOffset: 0, extentOffset: _typed.text.length);
      });

  void _onTyped(String text) => setState(() {
        _error = null;
        final date = parseTypedDate(text);
        if (date != null && _inRange(date)) _date = date;
      });

  void _accept() {
    if (_typing) {
      final words = MaterialLocalizations.of(context);
      final date = parseTypedDate(_typed.text);
      if (date == null || !_inRange(date)) {
        setState(() => _error = date == null ? words.invalidDateFormatLabel : words.dateOutOfRangeLabel);
        return;
      }
      _date = date;
    }
    Navigator.of(context).pop(_date);
  }

  @override
  Widget build(BuildContext context) {
    final words = MaterialLocalizations.of(context);
    final look = DatePickerTheme.of(context);
    final header = SizedBox(
      height: 120,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 24, end: 12, bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 16),
          Text(words.datePickerHelpText, maxLines: 1, overflow: TextOverflow.ellipsis, style: look.headerHelpStyle),
          const Spacer(),
          Row(children: [
            Expanded(child: Text(words.formatMediumDate(_date), maxLines: 1, overflow: TextOverflow.ellipsis, style: look.headerHeadlineStyle)),
            IconButton(
              icon: Icon(_typing ? Icons.calendar_today : Icons.edit_outlined),
              color: look.headerForegroundColor,
              tooltip: _typing ? words.calendarModeButtonLabel : words.inputDateModeButtonLabel,
              onPressed: _toggle,
            ),
          ]),
        ]),
      ),
    );
    final actions = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(words.cancelButtonLabel)),
        const SizedBox(width: 8),
        TextButton(onPressed: _accept, child: Text(words.okButtonLabel)),
      ]),
    );

    return Dialog(
      backgroundColor: look.backgroundColor,
      surfaceTintColor: look.surfaceTintColor,
      shape: look.shape,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 328,
        child: LayoutBuilder(builder: (context, room) {
          if (_typing) {
            return SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                header,
                Divider(height: 0, color: look.dividerColor),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                  child: TextField(
                    controller: _typed,
                    autofocus: true,
                    keyboardType: TextInputType.datetime,
                    textInputAction: TextInputAction.done,
                    onChanged: _onTyped,
                    onEditingComplete: _accept,
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      labelText: words.dateInputLabel,
                      hintText: words.dateHelpText,
                      errorText: _error,
                    ),
                  ),
                ),
                actions,
              ]),
            );
          }
          // Lower than this (a phone on its side) the calendar scrolls
          final low = room.maxHeight < 400;
          final calendar = SizedBox(
            height: low ? 512 : room.maxHeight.clamp(0, 512),
            child: Column(children: [
              header,
              Divider(height: 0, color: look.dividerColor),
              Expanded(
                child: CalendarDatePicker(
                  initialDate: _date,
                  firstDate: widget.firstDate,
                  lastDate: widget.lastDate,
                  currentDate: DateUtils.dateOnly(widget.initialDate),
                  onDateChanged: (date) => setState(() => _date = date),
                ),
              ),
              actions,
            ]),
          );
          return low ? SingleChildScrollView(child: calendar) : calendar;
        }),
      ),
    );
  }
}
