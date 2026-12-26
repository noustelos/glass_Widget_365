/// The words of the screens. The widget is Greek unless its address ends in `?lang=en`.
class Words {
  final String language, dateLocale;
  final String tomorrow, life, menu, closeMenu, share, copy, searchAndCalendar, calendar, close, another;
  final String search, searchHint, notFound, place, noPlace, translation, reminder, reminderOff, reminderOn, reminderBlocked, site;
  const Words({
    required this.language, required this.dateLocale,
    required this.tomorrow, required this.life, required this.menu, required this.closeMenu, required this.share, required this.copy,
    required this.searchAndCalendar, required this.calendar, required this.close, required this.another,
    required this.search, required this.searchHint, required this.notFound, required this.place, required this.noPlace,
    required this.translation, required this.reminder, required this.reminderOff, required this.reminderOn, required this.reminderBlocked, required this.site,
  });

  /// How many more have their name day; a tap shows them. Never broken in two.
  String more(int count) => isEnglish ? 'and\u00a0$count\u00a0more' : 'και\u00a0$count\u00a0ακόμη';

  bool get isEnglish => language == 'en';

  static Words of(Uri address) => address.queryParameters['lang'] == 'en' ? english : greek;

  static const greek = Words(
    language: 'el', dateLocale: 'el_GR',
    tomorrow: 'Αύριο: ', life: 'Βίος στη Βικιπαίδεια', menu: 'Μενού', closeMenu: 'Κλείσιμο μενού', share: 'Κοινοποίηση', copy: 'Αντιγραφή',
    searchAndCalendar: 'Αναζήτηση και ημερολόγιο', calendar: 'Ημερολόγιο', close: 'Κλείσιμο', another: 'Νέο',
    search: 'Αναζήτηση...', searchHint: 'Αναζητήστε όνομα...', notFound: 'Δεν βρέθηκε.\nΔοκιμάστε άλλο όνομα ή εορτή.',
    place: 'Πόλη ή νησί...', noPlace: 'Δεν υπάρχει στη λίστα.\nΔιαλέξτε τον πιο κοντινό τόπο.',
    translation: 'Μετάφραση', reminder: 'Υπενθύμιση', reminderOff: 'Η υπενθύμιση ακυρώθηκε.', reminderOn: 'Η υπενθύμιση αποθηκεύτηκε για την εορτή στις ',
    reminderBlocked: 'Για να έρθει η υπενθύμιση, επιτρέψτε τις ειδοποιήσεις της εφαρμογής στις Ρυθμίσεις του κινητού.',
    site: 'https://365orthodoxy.com',
  );

  static const english = Words(
    language: 'en', dateLocale: 'en_GB',
    tomorrow: 'Tomorrow: ', life: 'Life on Wikipedia', menu: 'Menu', closeMenu: 'Close menu', share: 'Share', copy: 'Copy',
    searchAndCalendar: 'Search and calendar', calendar: 'Calendar', close: 'Close', another: 'New',
    search: 'Search...', searchHint: 'Search for a name...', notFound: 'Not found.\nTry another name or feast.',
    place: 'Town or island...', noPlace: 'Not on the list.\nChoose the nearest place.',
    translation: 'Translation', reminder: 'Reminder', reminderOff: 'The reminder was cancelled.', reminderOn: 'A reminder was saved for the feast on ',
    reminderBlocked: 'For the reminder to come, allow notifications for this app in the settings of your phone.',
    site: 'https://365orthodoxy.com/en',
  );
}
