# The widget in English

Approved by the owner in conversation on 26 December 2026.

## Why
365orthodoxy.com/en shows the Greek widget. English-speaking visitors, many of them with Greek names, should be able to use it and
find when their name day is.

## What
- Everything is in English except the ancient Greek text. The translation switch shows English.
- Greek names in Latin letters. Search finds the same day for `nikos`, `Nikolaos`, `Nicholas`, `Νίκος`, and for the usual other
  spellings (Giorgos, Yiorgos, George).
- Saints and feasts in the form the English-speaking Orthodox Church uses, checked against a published calendar.
- The «i» opens the English Wikipedia, each article read and checked as the Greek ones were; no article, no «i».
- Scripture from public-domain translations: New Testament from the World English Bible, Old Testament from Brenton's Septuagint
  (same text and psalm numbers as ours). Fathers, hymns and the Gerontikon: a public-domain translation where one exists, otherwise our
  own from the ancient text, marked so that an English-speaking Orthodox reader can check it.

## What must not happen
- The Greek widget does not change, and does not download the English data.
- Nothing goes live before it is whole and the owner has approved it. No text or name from memory without a check.
- No new button on the card.

## Approaches
1. **One widget, two languages (chosen).** Every fix is made once.
2. A second app for English: every fix twice, and the two would drift apart.
3. Automatic translation in the browser: wrong for saints' names and Scripture.

## How
- `?lang=en` in the address opens it in English; `en.html` of the landing page will ask for it. Without it, Greek.
- `assets/data/en.json`, loaded only in English, is keyed by the Greek text: `names`, `saints`, `texts`, `references`, `links`.
  A test fails if a Greek name, title or text has no English.
- `lib/english.dart` turns a Greek day into an English one with the same fields, so the screens stay the same code.
- `lib/latin_search.dart` compares names by sound, so that spellings do not matter. Greek letters use the present search.
- `lib/words.dart` holds the words of the screens in both languages. Dates are British (26 December), the week starts on Monday.

## Order
1. Names, search, saints, buttons, calendar, places.
2. Texts, with ancient and English side by side for the owner's approval.
3. Wikipedia links.
4. `en.html` asks for the English widget; then live.
