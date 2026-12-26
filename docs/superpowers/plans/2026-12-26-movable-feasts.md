# Movable Feasts Implementation Plan

**Goal:** Correct feasts for every year, computed from Orthodox Pascha.
**Architecture:** Pure Dart `ChurchCalendar` (fixed + movable entries) and pure `greek_search.dart`; `main.dart` consumes both.
**Spec:** `docs/superpowers/specs/2026-12-26-movable-feasts-design.md`
**Constraints:** Flutter 3.24.5; web background stays transparent; no push to `main`.

## Review Focus
- Transferred feast vs. Bright Week in the same slot (2022, 2024, 2027)
- 29 February
- 31 December → 1 January "tomorrow"
- Long feast names in the never-before-shown "Αύριο" banner
- Reminder button on a random quote (has no date)

## Tasks
- [x] 1. `lib/church_calendar.dart`: `DateTime orthodoxPascha(int)`, `ChurchCalendar(fixed, movable)` with `entryFor(DateTime)` and `upcoming(DateTime)`; `test/church_calendar_test.dart`
- [x] 2. Data: `assets/data/movable.json`, fixed saints for the vacated April days; data checks in the same test
- [x] 3. `lib/greek_search.dart`: `normalizeGreek(String)`, `searchSaints(List, String)`; `test/greek_search_test.dart`
- [x] 4. Wire into `lib/main.dart` (today, tomorrow, date picker, search, reminders) with an injectable clock; `test/widget_test.dart`
- [x] 5. Update `CLAUDE.md`; analyze, test, web build, visual check
