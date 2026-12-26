# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Paused until about March-April 2027 (the owner, 26 December 2026)

The web widget is live and finished. The apps are paused: do not go on with them, nor remind the owner of them, until the owner brings them up. The idea
then is to pay the stores' fees and try them for a year.
- All the app work is on branch `feat/ios-widget` (also on GitHub, as a backup), not on `main`. It also changes `lib/`, so merging it into `main` puts a new web widget live: look at it first.
- The iPhone app opens and works in the simulator, with its icon, name, widgets and reminders. Android was never built.
- To do when it starts again, in this order: (1) see what changed in Xcode, iOS and the stores' rules since December 2026; (2) the owner decides whether the app shows
  which of the phone's contacts celebrate, as nearly every similar app does (ours does not); (3) the privacy manifest; (4) CocoaPods (ask before downloading) and the
  usual `flutter build ipa`; (5) a real iPhone and an iPad; (6) submission. Details in «Pending work» below.
- **Xcode, its simulator and Flutter were removed from this Mac on 26 December 2026** (the owner's wish, to be downloaded again then). Before any `flutter` command:
  `git clone --depth 1 --branch 3.24.5 https://github.com/flutter/flutter.git ~/fvm/versions/3.24.5`, which `.fvm/flutter_sdk` points to, then
  `.fvm/flutter_sdk/bin/flutter pub get`. Until then no test can run here, so nothing in `lib/` or `assets/data` should go live. Xcode comes from the App Store, and the simulator from Xcode.
- Nothing has to be done by hand in between: the feasts of every year are computed.

## What this is

"Orthodoxy 365" — a Greek Orthodox daily-saint / daily-quote glassmorphic widget. One Flutter codebase serves three targets:

1. **Web widget** (primary, live today): built to `build/web`, deployed to Cloudflare Pages (project `bible-quotes-widget`) and embedded on 365orthodoxy.com. The page background is deliberately **transparent** (`web/index.html` body, `scaffoldBackgroundColor`, `canvasColor`) so it can sit over the host site — never add an opaque background.
2. **iOS app** (App Store prep): bundle id `com.orthodoxy365.orthodoxyWidget365`, plus a native WidgetKit extension.
3. **Android app** (Play Store prep): application id `com.orthodoxy365.orthodoxy_widget_365`.

All UI text is Greek; the `el_GR` locale is initialized in `main()` before `runApp` and in test `setUpAll` — anything using `DateFormat(..., 'el_GR')` depends on it.

## Flutter version — pinned via FVM

The project is pinned to **Flutter 3.24.5** (`.fvmrc`). The CI workflow uses the same version. Use `fvm flutter ...` for all commands; a plain `flutter` may be a different SDK. The pin matters because the web build uses `--web-renderer html`, a flag removed in newer Flutter versions.

## Commands

```bash
fvm flutter pub get                 # dependencies
fvm flutter analyze                 # lint (flutter_lints defaults)
fvm flutter test                    # all tests
fvm flutter test test/widget_test.dart   # single test file
fvm flutter run -d chrome           # run web locally
./build_app                         # web release build (HTML renderer) + copies assets/data into build/web/assets
```

Note: `./build_app` calls `~/development/flutter/bin/flutter` directly (not FVM).

Store builds:

```bash
fvm flutter build appbundle --release        # Android (Play Store)
fvm flutter build ipa --release              # iOS (App Store; CocoaPods under ios/)
```

## Files that macOS moves to iCloud (seen 26 December 2026)

The Desktop is kept in iCloud. When the disk is nearly full, macOS empties the local copy of files that were not used lately and keeps them only
in iCloud. Nothing is lost: the file is still listed and comes back when it is opened. But a build or a test that reads thousands of them seems to hang.
- Before a slow build, count them: `find . -type f -flags +dataless | wc -l`
- Bring them back, many at once (needs the internet): `find . -type f -flags +dataless -print0 | xargs -0 -P 16 cat > /dev/null`
- It happens to `.git` too: a push then stops with «mmap failed: Operation timed out». Bring the files back with the same command (`find .git ...`) and push again.
- Do not reinstall or delete anything because of this. macOS had also emptied Playwright's browsers (`~/Library/Caches/ms-playwright`): run the
  tests with the installed Chrome (`channel: 'chrome'`).

## Deployment

Pushing to `main` triggers `.github/workflows/deploy.yml`: Flutter 3.24.5 → `flutter build web --web-renderer html --release` → Cloudflare Pages. So **deployment to production happens on every push to main**, and the workflow runs no tests: run them first.

- Keep `--web-renderer html` there. Without it (until the audit of 26 December 2026) Chrome fetched 2.2 MB of CanvasKit and fonts from Google, and the moon was drawn dark.
- Keep `{{flutter_service_worker_version}}` in `web/index.html`. With a fixed number there, returning visitors got the previous version on their first visit after each deployment.

Quirk: ~105 files under `build/web/` are committed to git (the deploy predates CI). CI rebuilds from source, so local `build/web` diffs (e.g. `flutter_bootstrap.js`) are noise — don't treat them as meaningful changes, but don't casually delete the tracked files either.

## Architecture

### Dart app

The UI lives in `lib/main.dart`. Pure-Dart files hold the logic: `lib/church_calendar.dart` (Pascha, movable feasts, entry per date), `lib/greek_search.dart` (search) and `lib/places.dart` (places for the sun times). `OrthodoxyApp` takes a `clock`, so tests can check any day. `main.dart` contents:

- **`OrthodoxyHomePage`** — the entire app state: today/tomorrow data, search, date picker, reminders, and a three-layer stacked UI (main card → "micro drawer" toolbar → full-screen "macro drawer" with search/calendar). All sizes are proportional to a clamped width `w` (300–380px) so the widget scales — keep new UI dimensions as multiples of `w`, not absolute pixels.
- **`GlassWidget`** — the reusable glassmorphism container (BackdropFilter blur + gradient borders/shadows, all proportional to width). Every card uses it.
- **`_showDay`** — today's data; a timer runs it again within a minute after midnight, so a page left open moves to the new day.
- **`lib/host_page.dart`** — on the web, the message `365orthodoxy:home` from the page around the widget brings it back to its first view
  (`_goHome`: drawers, calendar and search closed; the chosen place stays). The landing page sends it when the opened phone is closed.
  Copy and share work inside another page only if its iframe has `allow="clipboard-write; web-share"`.
- **`lib/look.dart`** — every colour of the widget, between the dark look and a light one for light backgrounds (approved by
  the owner and live, 26 December 2026). The page around it changes the look with `365orthodoxy:light` / `365orthodoxy:dark`, or starts light with `?look=light`;
  the widget says `365orthodoxy:ready` when it listens. A new colour goes there, never into `main.dart`. The calendar is wine red in both looks. The
  iPhone widget has its own light look (`FeastLook`, below).
- **The calendar** (from 2024 to four years ahead; `_selectDate`, `_calendarTheme`, `lib/date_dialog.dart`: our own dialog, because in Flutter's one Enter goes to «Ακύρωση») — Greek, week from Monday (`flutter_localizations`), in the widget's wine red, gold and Didot. No dark
  sheet behind it on the web, where it would show as a square inside the phone.
- **A day in the panel** (`_buildSelectionView`) — the row «Μετάφραση» (switch), copy, share stays in view; only the text above it scrolls (about one day in 17 at 300 px, none at 380). Copy and share, here and on the card, send the text that is showing (ancient or translation) with its source: the owner's choice. The switch needs its word: with only a globe beside it the owner did not remember what it did.
- **`AstroEngine`** — sunrise/sunset (NOAA's equations; within a minute of the US Naval Observatory's published times, see `test/sun_times_test.dart`) and moon phase. The visitor picks the place in the search panel; Athens is the default and the name is always shown. Times are always Greek time (`Europe/Athens` via `timezone`), never the visitor's zone.
- **`lib/places.dart`** — the 93 towns and islands of Greece and Cyprus (coordinates from GeoNames, not from memory), Athens first and the rest alphabetical, with other words people may search for (town, island group, region). No location permission is asked, on purpose.
- **`MobileBackground`** — dark gradient + radial orbs rendered behind the widget stack **only when `!kIsWeb`**, so the glass blur has something to act on in the standalone apps. On web nothing is rendered and the page stays transparent.

### Data: static JSON assets

`assets/data/{january..december}.json` — one entry per day: `id`, `date` ("2026-MM-DD"), `display_date` (Greek), `saint`, `priority` (higher = major feast; `1`/`100` used for major), `quote` (ancient Greek, polytonic), `translation` (modern Greek), `reference`, `wiki_url`. `extra_quotes.json` feeds the random-quote button.

The month files hold **fixed feasts only**; the year in `date` is ignored. `movable.json` holds the Easter cycle: either `pascha_offset` (days from Pascha), or `fixed_date` + `transfer_from` + `transfer_offset` + `transferred_saint` for St George and St Mark, who move to Bright Monday / Tuesday when Pascha falls on or after `transfer_from`. `ChurchCalendar.entryFor(date)` picks what a day shows (movable before fixed; higher `priority` between movables) and `upcoming(from)` gives every feast at its next occurrence, for search and reminders. No yearly data update is needed.

`names.json` says **who celebrates** (added 26 December 2026; the owner: the page asks «Ποιος γιορτάζει σήμερα;», so the answer must be
names, with the feast smaller under them). `fixed` by month and day, `movable` by `pascha_offset`, by the moved days of St George and
St Mark, or by `sunday_from` (Sunday of the Forefathers). Each has `names` (shown, everyday forms, the main saint's first), `also` (other forms
and rarer names, for search only) and `rank` (which names go first when a movable and a fixed name day meet).
- A name is there only if at least two of three published name-day lists have it on that day: github.com/pasiopou/grecal (MIT, also the
  source of `rank`), alexstyl/Greek-namedays (Unlicense), stavros-melidoniotis/greek-namedays. `tool/namedays/shown.txt` is our own
  choice and order of the shown names. No name from memory: check any new one the same way.
- 288 fixed days have names. The rest have none in the lists, and show the feast alone.
- `ChurchCalendar` adds `names`, `also` and `feast_first` to each entry. `feast_first`: on Pascha, Great Week and the other great days of
  the Easter cycle the feast stays large and the names go under it.
- The card shows up to four names and «και 5 ακόμη» when there are more; a tap on them opens the panel with all of them. The owner wants
  no «κ.ά.» (nor "etc.") anywhere.

`wiki_url` is what the «i» on the card opens. Checked on 26 December 2026: of 367 links, 158 opened no page, 7 a list of namesakes and
6 another saint or thing. Each new one was chosen by reading the article (its feast day, or who the saint was), never by guessing the title.
- 98 entries have an empty `wiki_url`, because the Greek Wikipedia has no article for them; then the «i» is not shown.
- Good source for titles: the page «Πύλη:Ορθοδοξία/Εορτολόγιο/11 Νοεμβρίου» of the Greek Wikipedia, one per day.
- Beware of namesakes: Ακυλίνα (13/6) is not the new martyr of Zagliveri, Βονιφάτιος (19/12) not the one of Germany, Ανθούσα (12/4)
  not the one of 27 July, Ζαχαρίας (5/9) is the father of the Forerunner.
- `python3 tool/check_wiki_links.py` checks that all links open an article (about a minute). It cannot tell whether it is the right saint.

`assets/official_data_2026.rtf` is the source document the JSON was derived from.

### Search (Greek-specific)

`normalizeGreek` strips polytonic and monotonic diacritics and uppercases; all matching uses this form. `searchSaints` matches names in any case ending (titles are mostly genitive: Δημήτριος ~ Δημητρίου), nicknames (`_nicknames`), and names whose feast has another title (`_phrases`, e.g. Μανώλης → 26 December), then ranks by `priority`. A name in `names.json` comes before all of these.

### Reminders

The bell is hidden on web, where notifications are never delivered. `lib/reminders.dart` sets a notification for 09:00, on the phone's own clock,
on the day before a feast. Each one set is a key in `SharedPreferences`: the feast's date with the real year, e.g. `2027-10-26`, holding the `id` of
the entry. The only other key is `place`, the chosen place for the sun times.
- The phone's permission question comes with the first bell, never at opening. If the visitor refuses, nothing is saved and `words.reminderBlocked` says where to allow it.
- At every opening `_renewReminders` forgets the past ones and sets the coming ones anew (another time zone, a phone restored from a backup).
- `ChurchCalendar.upcoming` runs each time a day with a bell is drawn, and dates in local time are slow on the iPhone (57 ms per 1000 in the
  simulator, against 0.1 for UTC). So the movable name days are worked out once per year: from 900 to 75 ms.

### iOS WidgetKit extension (`ios/OrthodoxyWidget/`)

Native SwiftUI home-screen widget (`com.orthodoxy365.orthodoxyWidget365.OrthodoxyWidget`), medium, small and lock screen (rectangular), iOS 16.2+.
It does not need the app to be opened: `assets/data` and GFS Didot are bundled with it straight from `assets/`.
- `ChurchCalendar.swift` is the Swift twin of `lib/church_calendar.dart`. **Change both together.**
- Large text: who celebrates; small text under it: the feast (the other way round on the great days of the Easter cycle). The lock
  screen has only the large one. `Feast.title` and `subtitle` match `feastTitle` in `lib/church_calendar.dart`.
- `FeastView.swift` holds the design. `FeastLayout` picks the largest size at which the text fits, so nothing is ever cut.
- `FeastLook` (same file) holds the colours: dark, and light when the phone is set to light (26 December 2026, on branch `feat/ios-widget`;
  approved by the owner). It follows the phone's appearance, never the wallpaper, which a widget cannot see. The lock screen
  is always white: the phone colours it itself. So do the clear and the tinted home screens.
- `OrthodoxyWidget.swift` holds the timeline: now, then each of the next seven midnights, on the phone's own clock.
- `tool/ios_widget_check/run.sh` (a Mac, no Xcode needed) compiles it, compares it with the app for every day of 2026-2045
  checks that every text fits at every widget size and that every word stands out from its background in both looks. Run it after any change to the data, the calendar or the widget.
  `run.sh out.png 2027-01-06 ...` also draws those days.

Keep this file's pending lists up to date after every piece of work (the owner asked for it).

## Pending work: home-screen widgets (26 December 2026)

**Xcode 27.3 with the iOS 27.3 simulator was used on 26 December 2026 and removed the same day (see «Paused»). Still on hold: the Android SDK
(do not install it) and submitting to the App Store or Google Play, until the owner brings them up.**

All sizes are drawn here: https://claude.ai/artifact/4cMErwRZqemdGDF8bAKDnu (the owner approved all of them on
26 December 2026). Every feast title and quote was tested and fits in each size.
- **Changed after that drawing (the owner, 26 December 2026): on small and lock screen the date must be large, not a small line above
  the name.** Small (iPhone and Android): the day as a big Didot number, the month under it, then the saint. Lock screen: the date in
  large letters, then the saint. The reel on the landing page and `FeastView.swift` show the new look; the drawings above do not yet.
- iPhone (pt, on a 390x844 screen): small 158x158 date + saint; medium 338x158 + quote; large 338x354 + translation and
  reference; lock screen 160x72 date + saint (the phone's own
  date line above the clock is small and cannot be changed by an app). Left out: the lock screen's circle (no room
  for a name) and its single line (about 4 titles in 10 would be cut).
- Android (dp, estimate for a 5-column home screen; the user resizes them, and other phones differ): 2x1 130x102 and
  2x2 130x220 date + saint; 5x1 349x102 date + saint; 5x2 349x220 + quote; 5x3 349x338 + translation and reference. In-between
  sizes (3x1, 4x1, 3x2, 4x2, 4x3) fit too. At two columns wide, «Κωνσταντινουπόλεως» needs the break «Κωνσταντινου-πόλεως».
- Medium should be the default size on both; the owner finds a widget that fills the screen unappealing.

Code: iPhone medium, small and lock screen are written on branch `feat/ios-widget`. On 26 December 2026 they were built with Xcode 27.3
and seen in the simulator (iPhone 17, iOS 27.3), all three sizes, also on Pascha, Great Friday, 29 February and the days with the
smallest text: everything fits, and the day changes by itself.
- The extension was built alone, in a copy, inside a small host app. The whole
  Flutter app was then built too, without CocoaPods (`flutter assemble`, the plugins compiled by hand); it opens
  and works on iOS 27.3 (see «App Store blockers»): share, the «i», the bell, going away and coming back. Not tried yet: the usual `flutter build ipa`, a real iPhone, other phone sizes.
- Seen in the simulator on 26 December 2026: the light and dark look, medium and small; the small one also on the clear and tinted home screens.
  After a new build the lock screen may show the old picture for some seconds.
- iOS drops the matrix of a font in a widget, so the quote is slanted with `transformEffect`. The check on the Mac does not show such things.
- iOS 27 lays a light gloss over every widget's background (about 12% white at the top, 4% at the bottom); our colours are not changed.
- `simctl install` alone may not offer the widget: open the app once after installing.
- If the build reports a cycle, move "Embed Foundation Extensions" above "Thin Binary" in the Runner target. The app group in
  `OrthodoxyWidgetExtension.entitlements` is no longer used. Android has no code yet. The phone on the landing page should
  one day show the same design.

## Names of the day: no «κ.ά.» (the owner, 26 December 2026)

The owner: the widget is useful because of the name days, and nobody should have to look elsewhere for the names behind «κ.ά.».
- **Decided by the owner (26 December 2026):** not every name has to be shown (not the 17 of 1 September). On every date the names go by
  the saint: first those of the main saints of the day, then the secondary ones, the venerable (όσιοι), the confessors and so on.
- **Approved by the owner and live (26 December 2026); the iPhone part is on branch `feat/ios-widget`:**
  - 37 days have a new order, main saint first (`names.json` and `tool/namedays/shown.txt`). The source is the saint of our own calendar and
    the heading of the day in the Menaion (`https://glt.goarch.org/texts/Sep/Sep01.html`, one page per day). 13/12 stays Στράτος first: the
    Menaion names St Eustratius and his companions before St Lucy.
  - On about 86 days no shown name comes from the saint in our title, so nothing says which name goes first; there the
    order is still the commonest name first, except where the Menaion's heading has one of the names.
  - **«κ.ά.» is shown nowhere (the owner, 26 December 2026: «θέλω να μη φαίνεται καθόλου»), nor "etc." in English. Do not bring it back.**
  - Up to four names are shown, in 40 letters (`shownNames`, `shownLength`), instead of two or three. On the card they take two lines
    (`inTwoLines`); a card under 340 px with the line about tomorrow keeps one.
  - Only the card, where a tap opens every name, says how many are left: a small gold underlined «και 5 ακόμη» (`Words.more`, `namesLeft`).
    The line about tomorrow, the search results and the iPhone widget show names alone.
  - The iPhone widget shows as many names as stay easy to read (`FeastLayout.init`), so the small one sometimes shows two.
- Proposed, not decided: (1) a tap on the iPhone widget opens the panel with every name (`widgetURL`; now it opens the app, whose card says
  «και 5 ακόμη»); (2) the everyday forms of `also` in the panel, under the names.
- The reel and the link pictures have no «κ.ά.» either (approved and live, 26 December 2026), nor the reel's copies on noustelos.gr.

## English (approved by the owner and live, 26 December 2026)

Opened with `?lang=en` in the address; without it the widget is Greek and does not even download the English data. The approved design is
`docs/superpowers/specs/2026-12-26-english-widget-design.md`. Everything is in English except the ancient text.
- `lib/words.dart` holds the words of the screens in both languages: a new word on a screen goes there, never into `main.dart`.
- `assets/data/en.json` is keyed by the **Greek text** (`saints`, `references`, `texts`, `links`). Change a Greek title or
  reference and its key must change too; `test/english_test.dart` fails if one has no English.
- `lib/english.dart` turns a Greek day into an English one with the same fields (`greek` holds the original).
- `lib/latin_search.dart`: names are spelled by the passport rule (ELOT 743), not stored. Search compares sounds (Giorgos, Yiorgos) and
  knows English forms (Nicholas, John). For all 593 shown names it gives first the same day as the Greek search.
- Titles were checked word by word against two published calendars (the English Wikipedia's «Eastern Orthodox liturgics» pages and
  orthocal.info). Psalms and Kingdoms are marked (LXX), because English Bibles number them differently.
- `texts` (449, 26 December 2026): where each comes from is in `tool/english_text_sources.json`. 340 are copied word for word from
  public-domain translations, checked by script: World English Bible (New Testament), Brenton (Old Testament), King James or American
  Standard where those two do not say what our Greek says, Hapgood's Service Book of 1906 (hymns), Ante-Nicene and Nicene Fathers.
  109 are `ours`, made from the ancient text, because no free translation was found or it says something else. An English-speaking
  Orthodox reader should read those. A new text needs its English and its source: `test/english_test.dart` fails without them.
- A few references differ from the Greek ones, because English Bibles number the verse differently (Κατά Ιωάννην 1:48 is John 1:47).
- The owner approved the texts on 26 December 2026 (side by side: https://claude.ai/artifact/VSHA4Hm3FdtPqmBTwRpocm).
- `links` (341, 26 December 2026): what the «i» opens, in the English Wikipedia. Chosen as the Greek ones were: the article was opened, and
  its feast day or its story compared with ours. 43 of the 382 titles have no article, so no «i». `python3 tool/check_wiki_links.py en` checks
  that all open. Namesakes left out on purpose: Theodora of Thessaloniki (29/8, ours is 5/4), Orestes of Cappadocia (13/12, ours 10/11),
  Saint George for George of Cyprus. For 7/5 the link is Cyril of Jerusalem, whose article tells of the cross in the sky.
- The English page of the landing site (365orthodoxy.com/en) asks for `?lang=en`; its film and link picture show the English
  widget too. To do: the 109 texts marked `ours` are to be read by an English-speaking Orthodox reader.
- Do not run two `flutter test` commands at once: they write to the same `build/unit_test_assets` and one may crash. One command with
  several files is fine.

## The quotes (checked 26 December 2026)

Approved by the owner and put live on 26 December 2026. The owner wants the Greek to be exact; clergy are part of the audience.
- All 384 dated and movable entries were compared with the Church's text (saint.gr Bible, the service books on glt.goarch.org,
  the Ladder and St Maximus on el.wikisource). Every `quote` is now polytonic; modern Greek and paraphrases were replaced.
- Rules for any new quote: copy it from a source, never from memory; polytonic, final full stop, `’` for elision; the
  `translation` must say what the `quote` says; never name a saint as the author without a source.
- `reference` has one style: «Κατά Ματθαίον 5:8», «Α΄ Προς Κορινθίους 13:8», «Ψαλμός 33:15» (Septuagint numbers),
  «Απολυτίκιο Αγίου Νικολάου», «Άγιος Ιωάννης της Κλίμακος».
- Still open, for the owner's philologist friend (old and new side by side: https://claude.ai/artifact/MdB1NVZ5nLt3fvQo7CqcFM): 2/1, 4/2, 2/5, 12/5, 12/7, 14/7, 24/8, 21/10, 9/11, 2/12, 7/12, 29/12 (day/month).
- The random quotes (`extra_quotes.json`) were checked the same way: 256 became 207, approved by the owner and put live on
  26 December 2026. Old and new side by side: https://claude.ai/artifact/5dSb4MZ6RrteiVcm42mCKL
  - The sources also included the Gerontikon (alphabetical collection) and Nilus «Περὶ προσευχῆς» on ldysinger.com, and St Isaac
    on el.wikisource. `reference` for the Gerontikon: «Αββάς Ποιμήν, Γεροντικό», «Μέγας Αντώνιος, Γεροντικό».
  - Taken out: 49 modern sayings of Sts Porphyrios and Paisios, because no book and page could be found. They are still in git
    (`git show 8055a78:assets/data/extra_quotes.json`); each may come back once someone gives its book and page.
  - For the philologist, 8 (accents added by us, or no text to compare): seven of St Isaac, and «Δόξα τῷ Θεῷ πάντων ἕνεκεν.»

## The icon and the name (chosen by the owner, 26 December 2026)

Name under the icon: **365orthodoxy**, on iPhone and Android. Icon: wine red «365» in Didot with a gold bookmark, on the cream of the widget's light look.
On branch `feat/ios-widget`; seen in the iPhone simulator, light and dark.
- It is drawn in `tool/app_icon/icon.html`. After a change there, `tool/app_icon/draw.sh` (needs Chrome and ffmpeg) writes every size in `ios/` and `android/`. Never edit the pictures.
- Android 8 and later cuts the icon in its own shape, so there it has two layers and a wider margin (`mipmap-anydpi-v26/ic_launcher.xml`).
- Still Flutter's own logo: `web/icons/` of the widget's address (bible-quotes-widget.pages.dev), seen only by someone who saves that page on a phone. Not decided.
- The longer name for the App Store page (for example «365orthodoxy: Εορτολόγιο») is for the owner to decide when submitting.

## Pending work (store preparation backlog)

Agreed with the owner (July 2026) — do these when asked, roughly in this order:

### 1. Reminders: done for the iPhone (26 December 2026, on branch `feat/ios-widget`), Android written but never run
- Seen in the simulator (iPhone 17, iOS 27.3): the question at the first bell, refusing, allowing, a reminder arriving on the lock screen and with the app
  open, a second tap that really removes it, and renewal at opening. Not tried: a real iPhone.
- What was wrong: a second tap did not cancel the notification; the question came at opening and «αποθηκεύτηκε» was said even after a refusal; on
  Android nothing could ever arrive. An older note here said that the hour was wrong too: it was not.
- Android: permission, receivers (also after a restart), desugaring and `proguard-rules.pro` follow the plugin's instructions. No Android SDK, so it was not even
  built. Android Gradle plugin 7.3.0 with Gradle 8.10.2 probably do not work together: check first.

### 2. Play Store blockers (`android/`)
- Release builds are signed with **debug keys** (see TODO in `android/app/build.gradle`) — needs a keystore + `key.properties`.
- Flutter 3.24.5 defaults to targetSdk 34; Play requires 35 — set `targetSdkVersion 35` explicitly or upgrade Flutter (note the `--web-renderer html` conflict with newer Flutter).
- Name and icon: done (see «The icon and the name»), but never seen on Android.
- `lib/reminders.dart` gives the coloured `ic_launcher` as the small icon of a notification, which Android draws as a plain white shape: it needs a one-colour picture of its own.

### 3. App Store blockers (`ios/`)
- Done (26 December 2026, on branch `feat/ios-widget`): iOS 27 closes an app built with Xcode 27 that has no UIScene, and Flutter 3.24.5 has no scene
  delegate. `SceneDelegate` in `ios/Runner/AppDelegate.swift` and `UIApplicationSceneManifest` in `Info.plist` are ours, so Flutter stays at the version
  the web needs. **A newer Flutter (3.38 or later) brings its own `FlutterSceneDelegate`: then take ours out.** Plugins are registered in the scene, not in the app delegate.
- A black screen in the simulator after installing over a build without the scene is that build's saved state: uninstall it first. No one else has such a build.
- The least iOS is 15 (was 12), the lowest that Xcode 27 builds for.
- Name and icon: done (see «The icon and the name»).
- No `PrivacyInfo.xcprivacy` privacy manifest — required, especially since shared_preferences/UserDefaults is a required-reason API.

### ~~4. Mobile background design~~ — DONE (July 2026)
- Implemented as `MobileBackground` in `lib/main.dart`: a dark gradient with soft gold/blue radial orbs, rendered behind the widget stack only when `!kIsWeb`. The web build stays fully transparent — keep any future mobile-only chrome behind the same `kIsWeb` guard. Visual check on an iOS simulator / Android emulator is still pending.

### Smaller items
- Copy gives no sign that it worked. For the owner to decide.
- Share must say which button it comes from (`_buildShareButton`), or the sheet does not open on new iPhones and on any iPad. Seen working on the iPhone simulator; not tried on an iPad.
- Not tried yet on a real phone or in Safari: typing a date and Enter, share.
