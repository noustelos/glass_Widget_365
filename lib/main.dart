import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:async';
import 'dart:ui';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:math';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'church_calendar.dart';
import 'date_dialog.dart';
import 'english.dart';
import 'greek_search.dart';
import 'host_page.dart';
import 'look.dart';
import 'places.dart';
import 'reminders.dart';
import 'words.dart';


void main() {
  WidgetsFlutterBinding.ensureInitialized();
  listenToHostPage();
  final words = Words.of(Uri.base);
  initializeDateFormatting(words.dateLocale, null).then((_) {
    runApp(OrthodoxyApp(words: words));
  });
}

class OrthodoxyApp extends StatelessWidget {
  final DateTime Function() clock;
  final Words words;
  const OrthodoxyApp({super.key, this.clock = DateTime.now, this.words = Words.greek});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      // British English, for day-first dates and weeks from Monday
      locale: words.isEnglish ? const Locale('en', 'GB') : const Locale('el'),
      supportedLocales: const [Locale('el'), Locale('en', 'GB')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        primarySwatch: Colors.blue, 
        fontFamily: 'GFSDidot',
        canvasColor: Colors.transparent,
        scaffoldBackgroundColor: Colors.transparent,
      ),
      home: OrthodoxyHomePage(clock: clock, words: words),
    );
  }
}

class OrthodoxyHomePage extends StatefulWidget {
  /// Source of the current time; tests replace it to check specific days.
  final DateTime Function() clock;
  final Words words;
  const OrthodoxyHomePage({super.key, this.clock = DateTime.now, this.words = Words.greek});
  @override
  State<OrthodoxyHomePage> createState() => _OrthodoxyHomePageState();
}

class _OrthodoxyHomePageState extends State<OrthodoxyHomePage> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? todayData;
  Map<String, dynamic>? tomorrowData;
  Map<String, dynamic>? selectedResult; 
  List<dynamic> searchResultsList = []; 
  bool isLoading = true;
  bool showModernMain = false;
  bool showModernSearch = false; 
  bool isMicroDrawerOpen = false;
  bool isMacroDrawerOpen = false;
  
  SharedPreferences? _prefs;
  Set<String> _scheduledDates = {};
  final Reminders _reminders = Reminders();
  bool _renewed = false;

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  ChurchCalendar? _calendar;
  English? _english;
  Words get words => widget.words;
  late final Timer _dayTimer;
  String _shownDay = '';
  List<Map<String, dynamic>> upcomingFeasts = [];
  List<dynamic> extraQuotesData = [];
  String sunrise = "--:--", sunset = "--:--", moonIcon = "🌑", formattedDate = "";
  Place place = places.first;
  bool isPickingPlace = false;
  late final List<Place> _allPlaces = words.isEnglish ? placesInEnglish : places;
  late List<Place> placeResults = _allPlaces;
  static const String _placeKey = 'place';
  static final RegExp _reminderKey = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  /// 0 for the dark look, 1 for the light one; it moves when the page around the widget asks.
  late final AnimationController _day = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200), value: lightLook.value ? 1 : 0)..addListener(() => setState(() {}));
  Look get look => Look(_day.value);
  // The calendar is wine red in both looks
  final Color primaryGold = const Color(0xFFD4AF37), lightGold = const Color(0xFFF7E29F);

  @override
  void initState() {
    super.initState();
    _initPrefs();
    tz.initializeTimeZones();
    _calculateAstroData();
    loadAllDataSources();
    homeRequest.addListener(_goHome);
    lightLook.addListener(_changeLook);
    // A page or app left open past midnight moves to the new day
    _dayTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (dateKey(widget.clock()) != _shownDay) _showDay();
    });
  }

  @override
  void dispose() {
    _dayTimer.cancel();
    homeRequest.removeListener(_goHome);
    lightLook.removeListener(_changeLook);
    _day.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _changeLook() {
    final double end = lightLook.value ? 1 : 0;
    if (MediaQuery.of(context).disableAnimations) { _day.value = end; } else { _day.animateTo(end, curve: Curves.easeInOut); }
  }

  /// Back to the card as it first opens; only the chosen place is kept.
  void _goHome() {
    Navigator.of(context).popUntil((route) => route.isFirst); // an open calendar
    FocusManager.instance.primaryFocus?.unfocus();
    _searchController.clear();
    setState(() {
      isMicroDrawerOpen = isMacroDrawerOpen = false;
      showModernMain = showModernSearch = false;
      isPickingPlace = false;
      placeResults = _allPlaces;
      selectedResult = null;
      searchResultsList = [];
    });
  }

  Future<void> _initPrefs() async {
    _prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _scheduledDates = _prefs!.getKeys().where(_reminderKey.hasMatch).toSet();
      place = Place.named(_prefs!.getString(_placeKey));
    });
    _calculateAstroData();
    _renewReminders();
  }

  /// Once the days and what is saved are both there: past reminders are forgotten, the coming ones set anew.
  Future<void> _renewReminders() async {
    final prefs = _prefs, calendar = _calendar;
    if (prefs == null || calendar == null || _renewed) return;
    _renewed = true;
    final now = widget.clock();
    final Map<String, String> bodies = {};
    for (final day in {..._scheduledDates}) {
      if (day.compareTo(dateKey(now)) < 0) {
        await prefs.remove(day);
        _scheduledDates.remove(day);
      } else if (Reminders.timeFor(DateTime.parse(day)).isAfter(now)) {
        // The feast the visitor chose, when the day has more than one
        final all = calendar.upcoming(DateTime.parse(day)).where((e) => e['date'] == day);
        final feast = all.where((e) => '${e['id']}' == '${prefs.get(day)}').firstOrNull ?? calendar.entryFor(DateTime.parse(day));
        if (feast != null) bodies[day] = _reminderText(_told(feast)!);
      }
    }
    await _reminders.renew(bodies, title: words.reminder);
  }

  String _reminderText(Map<String, dynamic> feast) => '${words.tomorrow}${feastTitle(feast)}';

  /// The day in the language of the widget.
  Map<String, dynamic>? _told(Map<String, dynamic>? entry) => entry == null ? null : _english?.entry(entry) ?? entry;

  /// Today's and tomorrow's feasts, the coming ones for search, and the sun and moon.
  void _showDay() {
    _calculateAstroData();
    final calendar = _calendar;
    if (calendar == null) return;
    final now = widget.clock();
    setState(() {
      upcomingFeasts = [for (final e in calendar.upcoming(now)) _told(e)!];
      todayData = _told(calendar.entryFor(now));
      tomorrowData = _told(calendar.entryFor(DateTime(now.year, now.month, now.day + 1)));
    });
  }

  void _calculateAstroData() {
    final now = widget.clock();
    _shownDay = dateKey(now);
    final times = AstroEngine.sunTimes(now, place);
    setState(() {
      sunrise = times['sunrise']!; sunset = times['sunset']!;
      moonIcon = AstroEngine.getMoonPhaseIcon(now);
      formattedDate = DateFormat('EEEE, d MMMM yyyy', words.dateLocale).format(now);
    });
  }

  void _setPicking(bool open) => setState(() { isPickingPlace = open; placeResults = _allPlaces; });

  void _choosePlace(Place chosen) {
    place = chosen;
    _calculateAstroData();
    _setPicking(false);
    _prefs?.setString(_placeKey, chosen.name);
  }

  void _advancedSearch(String query) {
    setState(() { selectedResult = null; searchResultsList = words.isEnglish ? English.search(upcomingFeasts, query) : searchSaints(upcomingFeasts, query); });
  }

  /// The calendar in the widget's own wine red, gold and Didot.
  ThemeData get _calendarTheme {
    const wine = Color(0xFF4A111C), cream = Color(0xFFFBE3A6);
    Color? onDay(Set<WidgetState> states, Color normal) => states.contains(WidgetState.selected)
        ? wine
        : states.contains(WidgetState.disabled) ? Colors.white30 : normal;
    final gold = WidgetStateProperty.resolveWith<Color?>((states) => states.contains(WidgetState.selected) ? primaryGold : null);
    return ThemeData(
      brightness: Brightness.dark,
      fontFamily: 'GFSDidot',
      colorScheme: ColorScheme.dark(primary: primaryGold, onPrimary: wine, surface: wine, onSurface: Colors.white, onSurfaceVariant: cream),
      // Small enough for «Σεπτέμβριος 2027» in the narrowest widget
      textTheme: const TextTheme(titleSmall: TextStyle(fontSize: 11.5, letterSpacing: 0, fontWeight: FontWeight.bold)),
      textSelectionTheme: TextSelectionThemeData(cursorColor: primaryGold, selectionColor: primaryGold.withOpacity(0.35), selectionHandleColor: primaryGold),
      dividerTheme: DividerThemeData(color: primaryGold.withOpacity(0.35), thickness: 0.8),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: lightGold, textStyle: const TextStyle(fontFamily: 'GFSDidot', fontSize: 16, fontWeight: FontWeight.bold))),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: wine,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28), side: const BorderSide(color: Colors.white24, width: 0.8)),
        headerForegroundColor: Colors.white,
        headerHelpStyle: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
        headerHeadlineStyle: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
        dividerColor: primaryGold.withOpacity(0.35),
        weekdayStyle: TextStyle(color: primaryGold, fontSize: 15, fontWeight: FontWeight.bold),
        dayStyle: const TextStyle(fontSize: 16),
        dayForegroundColor: WidgetStateProperty.resolveWith((states) => onDay(states, Colors.white)),
        dayBackgroundColor: gold,
        todayForegroundColor: WidgetStateProperty.resolveWith((states) => onDay(states, lightGold)),
        todayBackgroundColor: gold,
        todayBorder: BorderSide(color: primaryGold),
        yearStyle: const TextStyle(fontSize: 16),
        yearForegroundColor: WidgetStateProperty.resolveWith((states) => onDay(states, Colors.white)),
        yearBackgroundColor: gold,
      ),
    );
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDialog<DateTime>(
      context: context,
      // On the site a dark sheet would show as a square around the widget
      barrierColor: kIsWeb ? Colors.transparent : null,
      builder: (context) => Theme(data: _calendarTheme, child: DateDialog(initialDate: widget.clock(), firstDate: DateTime(2024), lastDate: DateTime(widget.clock().year + 4, 12, 31))),
    );
    if (picked != null) {
      final result = _told(_calendar?.entryFor(picked));
      if (result != null) { setState(() { isPickingPlace = false; selectedResult = result; _searchController.clear(); searchResultsList = []; }); }
    }
  }

  /// Date of the feast's next occurrence that can still be reminded about,
  /// or null for items that are not feasts (random quotes).
  DateTime? _reminderFeastDate(Map<String, dynamic>? item) {
    final calendar = _calendar;
    if (calendar == null || item == null || item['id'] == null) return null;
    final now = widget.clock();
    DateTime next(DateTime from) =>
        DateTime.parse(calendar.upcoming(from).firstWhere((e) => e['id'] == item['id'])['date']);
    final feast = next(now);
    return Reminders.timeFor(feast).isAfter(now) ? feast : next(DateTime(feast.year, feast.month, feast.day + 1));
  }

  Future<void> _scheduleReminder(Map<String, dynamic>? item) async {
    final feast = _reminderFeastDate(item);
    if (feast == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final String key = dateKey(feast);
    if (_scheduledDates.contains(key)) {
      await _reminders.cancel(key);
      await _prefs?.remove(key);
      if (!mounted) return;
      setState(() { _scheduledDates.remove(key); });
      messenger.showSnackBar(SnackBar(content: Text(words.reminderOff)));
    } else if (!await _reminders.ask()) {
      messenger.showSnackBar(SnackBar(content: Text(words.reminderBlocked)));
    } else {
      await _reminders.set(key, title: words.reminder, body: _reminderText(item!));
      await _prefs?.setString(key, '${item['id']}');
      if (!mounted) return;
      setState(() { _scheduledDates.add(key); });
      final String when = DateFormat('d MMMM yyyy', words.dateLocale).format(feast);
      messenger.showSnackBar(SnackBar(backgroundColor: primaryGold, content: Text("${words.reminderOn}$when.", style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold))));
    }
  }

  /// The iPhone and the iPad open the share sheet only if told which button it comes from.
  Widget _buildShareButton(Map<String, dynamic>? item, bool modern, {required double size, ButtonStyle? style}) => Builder(builder: (context) => IconButton(
      style: style,
      icon: Icon(Icons.share, semanticLabel: words.share, color: look.on(Colors.white70), size: size),
      onPressed: () {
        final button = context.findRenderObject() as RenderBox;
        Share.share(_textToSend(item, modern), sharePositionOrigin: button.localToGlobal(Offset.zero) & button.size);
      }));

  /// Bell button, or nothing where a reminder cannot work: notifications are
  /// never delivered on web, and random quotes have no feast date.
  Widget _buildReminderButton(Map<String, dynamic>? item, Color idleColor) {
    final feast = kIsWeb ? null : _reminderFeastDate(item);
    if (feast == null) return const SizedBox.shrink();
    final bool isScheduled = _scheduledDates.contains(dateKey(feast));
    return IconButton(style: _rowButton, icon: Icon(isScheduled ? Icons.notifications_active : Icons.notifications_active_outlined, semanticLabel: words.reminder, color: isScheduled ? primaryGold : idleColor, size: 18), onPressed: () => _scheduleReminder(item));
  }

  Future<void> loadAllDataSources() async {
    // On the web each file is a request of its own; one lost on a weak signal must not leave the card empty.
    Future<T> read<T>(String name, [int retries = 3]) async {
      try {
        return json.decode(await rootBundle.loadString('assets/data/$name.json', cache: false)) as T;
      } catch (_) {
        if (retries == 0) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 600));
        return read<T>(name, retries - 1);
      }
    }
    Future<List<dynamic>> load(String name) => read(name);
    try {
      if (words.isEnglish) _english = English(await read<Map<String, dynamic>>('en'));
      final months = await Future.wait(monthAssets.map(load));
      final calendar = ChurchCalendar(fixed: [for (final m in months) ...m], movable: await load('movable'), names: await read<Map<String, dynamic>>('names').catchError((_) => <String, dynamic>{}));
      if (!mounted) return;
      _calendar = calendar;
      isLoading = false;
      _showDay();
      _renewReminders();
      sayReady();
    } catch (e) {
      debugPrint('Feast data failed to load: $e');
      if (mounted) setState(() => isLoading = false);
    }
    try {
      final extra = await load('extra_quotes');
      if (mounted) setState(() { extraQuotesData = extra; });
    } catch (e) {
      debugPrint('Extra quotes failed to load: $e');
    }
  }

  void _launchURL(String? url) async { if (url == null || url.isEmpty) return; final Uri uri = Uri.parse(url); if (await canLaunchUrl(uri)) await launchUrl(uri); }

  /// The ancient text, or its translation when the switch is on.
  static String _shownText(Map<String, dynamic>? item, bool modern) => item?[modern ? 'translation' : 'quote'] ?? '';

  /// Copy and share send what is on the screen, with its source.
  static String _textToSend(Map<String, dynamic>? item, bool modern) => '${_shownText(item, modern)}\n${item?['reference'] ?? ''}'.trim();

  void _getNewRandomQuote() {
    if (extraQuotesData.isEmpty) return;
    final random = Random();
    setState(() { isPickingPlace = false; _searchController.clear(); searchResultsList = []; selectedResult = _told(Map.from(extraQuotesData[random.nextInt(extraQuotesData.length)])); });
  }

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;

    // 1️⃣ ADAPTIVE RADIUS (0.085 for mature Apple feel)
    const double minWidgetWidth = 300;
    const double maxWidgetWidth = 380;
    final double w = screenWidth.clamp(minWidgetWidth, maxWidgetWidth).toDouble();
    final double dynamicRadius = w * 0.085;

    // PROPORTIONAL REFACTOR
    final double mainCardH = w * 0.75;
    final double macroHeight = w * 1.6;
    final double widgetTopPos = w * 0.05; 
    final double containerHeight = macroHeight + (w * 0.35);

    final bool isLargeScreen = screenWidth > 600;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(children: [
        // On web the page stays transparent (embedded on 365orthodoxy.com);
        // standalone mobile needs a backdrop for the glass blur to act on.
        if (!kIsWeb) const Positioned.fill(child: MobileBackground()),
        _buildWidgetStack(screenWidth, w, dynamicRadius, mainCardH, macroHeight, widgetTopPos, containerHeight, isLargeScreen),
      ]),
    );
  }

  Widget _buildWidgetStack(double screenWidth, double w, double dynamicRadius, double mainCardH, double macroHeight, double widgetTopPos, double containerHeight, bool isLargeScreen) {
    return Center(
        child: Transform.scale(
          scale: isLargeScreen ? 0.92 : 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SizedBox(
              width: w, 
              height: containerHeight, 
              child: Stack(
                alignment: Alignment.topCenter,
                clipBehavior: Clip.none,
                children: [
                  // MAIN CARD
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 500), 
                    top: widgetTopPos, 
                    left: 0, right: 0,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 500), 
                      opacity: isMacroDrawerOpen ? 0.0 : 1.0, 
                      child: IgnorePointer(
                        ignoring: isMacroDrawerOpen, 
                        child: _buildMainCard(w, mainCardH, dynamicRadius)
                      )
                    )
                  ),
                  // MICRO DRAWER
                  Positioned(
                    top: widgetTopPos + mainCardH + (w * 0.04), 
                    left: 0, right: 0,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 300), 
                      opacity: (isMicroDrawerOpen && !isMacroDrawerOpen) ? 1.0 : 0.0, 
                      child: IgnorePointer(
                        ignoring: !isMicroDrawerOpen || isMacroDrawerOpen, 
                        child: _buildMicroDrawer(w, dynamicRadius * 0.8)
                      )
                    )
                  ),
                  // MACRO DRAWER
                  _buildMacroDrawerIntegrated(w, macroHeight, widgetTopPos, dynamicRadius * 1.15),
                ],
              ),
            ),
          ),
        ),
    );
  }

  // As wide as a finger, but low, so that the quote keeps its room.
  static final ButtonStyle _cardButton = IconButton.styleFrom(minimumSize: const Size(48, 38), padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap);

  // Narrow enough for the translation switch, bell, copy and share in one line.
  static final ButtonStyle _rowButton = IconButton.styleFrom(minimumSize: const Size(40, 40), padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap);

  Widget _buildMainCard(double w, double h, double radius) {
    if (isLoading) return Center(child: CircularProgressIndicator(color: look.gold));
    bool isMajorHoliday = tomorrowData != null && (tomorrowData!['priority'] ?? 0) >= 100;
    bool isUserReminder = tomorrowData != null && _scheduledDates.contains(tomorrowData!['date'].toString());
    // On a narrow card the line about tomorrow leaves room for one line of names
    final bool tight = (isMajorHoliday || isUserReminder) && w < 340;

    return GlassWidget(
      look: look, width: w, height: h, radius: radius, 
      child: Column(children: [
        if (tomorrowData != null && (isMajorHoliday || isUserReminder))
          Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
            decoration: BoxDecoration(
              color: isUserReminder ? Colors.redAccent.withOpacity(0.15) : look.gold.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isUserReminder ? Colors.redAccent.withOpacity(0.3) : look.gold.withOpacity(0.3), width: 0.5),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(isUserReminder ? Icons.alarm_on : Icons.notification_important_rounded, color: isUserReminder ? Colors.redAccent : look.gold, size: 14),
              const SizedBox(width: 6),
              Flexible(child: Text("${words.tomorrow}${feastTitle(tomorrowData!, length: oneLine)}", maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: isUserReminder ? look.on(Colors.white70) : look.quote, fontSize: 11, fontWeight: FontWeight.bold))),
            ]),
          ),
        Text(todayData?['display_date'] ?? "", style: TextStyle(color: look.gold, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 1.4, shadows: look.engraved)),
        const SizedBox(height: 5),
        // 5️⃣ OPTICAL TYPOGRAPHY SCALING (who celebrates); a tap opens the panel with every name
        GestureDetector(
          onTap: () => setState(() { selectedResult = todayData; isPickingPlace = false; isMicroDrawerOpen = false; isMacroDrawerOpen = true; }),
          child: _buildTitle(todayData, w * 0.072, w * 0.042, shortNames(todayData, length: tight ? oneLine : shownLength), oneRow: tight, countLeft: true, shadows: look.engraved)),
        Divider(color: look.gold.withOpacity(0.3), thickness: 0.5, indent: 60, endIndent: 60),
        // 5️⃣ OPTICAL TYPOGRAPHY SCALING (Quote) — shrinks only when the space left is too small
        Expanded(key: const ValueKey('quote'), child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: w * 0.88, child: Text(_shownText(todayData, showModernMain), textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: w * 0.05, fontStyle: FontStyle.italic, color: look.quote, height: 1.2, shadows: look.engraved)))))),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          if ((todayData?['wiki_url'] ?? '').isNotEmpty) IconButton(style: _cardButton, icon: Icon(Icons.info_outline, semanticLabel: words.life, color: look.on(Colors.white38), size: 18), onPressed: () => _launchURL(todayData?['wiki_url']))
          else const SizedBox(width: 48),
          Flexible(child: Text(todayData?['reference'] ?? "", textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.on(Colors.white38), fontSize: 11))),
          // 7️⃣ ANIMATED ICON POLISH
          IconButton(
            style: _cardButton,
            onPressed: () => setState(() => isMicroDrawerOpen = !isMicroDrawerOpen),
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
              child: Icon(
                isMicroDrawerOpen ? Icons.keyboard_arrow_up : Icons.menu,
                key: ValueKey(isMicroDrawerOpen),
                semanticLabel: isMicroDrawerOpen ? words.closeMenu : words.menu,
                color: look.on(Colors.white70),
                size: 20,
              ),
            ),
          ),
        ]),
      ])
    );
  }

  Widget _buildMicroDrawer(double w, double radius) {
    // 4️⃣ PROPORTIONAL MICRO DRAWER HEIGHT
    return GlassWidget(
      look: look, height: w * 0.18, width: w, radius: radius, isLight: true, 
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _buildCustomSwitch(showModernMain, (v) => setState(() => showModernMain = v)),
        _buildShareButton(todayData, showModernMain, size: 20),
        IconButton(icon: Icon(Icons.copy, semanticLabel: words.copy, color: look.on(Colors.white70), size: 20), onPressed: () => Clipboard.setData(ClipboardData(text: _textToSend(todayData, showModernMain)))),
        IconButton(icon: Icon(Icons.grid_view_rounded, semanticLabel: words.searchAndCalendar, color: look.on(Colors.white), size: 22), onPressed: () => setState(() { isMicroDrawerOpen = false; isMacroDrawerOpen = true; })),
      ])
    );
  }

  Widget _buildMacroDrawerIntegrated(double w, double h, double topPos, double radius) {
    return Stack(children: [
      if (isMacroDrawerOpen) 
        Positioned.fill(child: GestureDetector(onTap: () => setState(() => isMacroDrawerOpen = false), child: BackdropFilter(filter: ImageFilter.blur(sigmaX: w * 0.04, sigmaY: w * 0.04), child: Container(color: Colors.transparent)))),
      AnimatedPositioned(duration: const Duration(milliseconds: 600), curve: Curves.easeOutQuart, top: topPos, left: 0, right: 0,
        child: IgnorePointer(ignoring: !isMacroDrawerOpen, child: AnimatedOpacity(duration: const Duration(milliseconds: 400), opacity: isMacroDrawerOpen ? 1.0 : 0.0,
          child: GlassWidget(
            look: look, width: w, height: h, radius: radius, 
            child: Column(children: [
              Text(formattedDate, style: TextStyle(color: look.on(Colors.white54), fontSize: 12)),
              const SizedBox(height: 5),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.wb_sunny_outlined, color: look.gold, size: 14), const SizedBox(width: 4),
                Text(sunrise, style: TextStyle(color: look.on(Colors.white), fontSize: 13, fontWeight: FontWeight.bold)),
                const SizedBox(width: 15), Text(moonIcon, style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 15), Text(sunset, style: TextStyle(color: look.on(Colors.white), fontSize: 13, fontWeight: FontWeight.bold)),
              ]),
              _buildPlaceButton(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                IconButton(icon: Icon(Icons.calendar_month, semanticLabel: words.calendar, color: look.on(Colors.white), size: 22), onPressed: () => _selectDate(context)),
                IconButton(icon: Icon(Icons.close, semanticLabel: words.close, color: look.on(Colors.white70), size: 18), onPressed: () => setState(() { isMacroDrawerOpen = false; isPickingPlace = false; })),
                TextButton.icon(onPressed: _getNewRandomQuote, icon: Icon(Icons.auto_awesome, color: look.gold, size: 18), label: Text(words.another, style: TextStyle(color: look.on(Colors.white), fontSize: 14, fontWeight: FontWeight.bold))),
              ]),
              if (isPickingPlace) Expanded(child: _buildPlaceList()) else ...[
              Container(margin: const EdgeInsets.symmetric(vertical: 8), height: 42, decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: look.gold.withOpacity(0.8), width: 1.5)),
                child: TextField(controller: _searchController, style: TextStyle(color: look.on(Colors.white), fontSize: 14), onChanged: _advancedSearch,
                  decoration: InputDecoration(hintText: words.search, hintStyle: TextStyle(color: look.on(Colors.white38)), prefixIcon: Icon(Icons.search, color: look.on(Colors.white38), size: 18), filled: true, fillColor: Colors.white.withOpacity(0.05), border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)))),
              Divider(color: look.line(Colors.white24), height: 1),
              Expanded(child: (selectedResult == null && searchResultsList.isEmpty) ? Center(child: _searchController.text.trim().isEmpty
                ? Text(words.searchHint, style: TextStyle(color: look.on(Colors.white24), fontSize: 13))
                : Text(words.notFound, textAlign: TextAlign.center, style: TextStyle(color: look.on(Colors.white54), fontSize: 13))) : (selectedResult != null) ? _buildSelectionView() : _buildSearchResultsList()),
              ],
              TextButton(onPressed: () => _launchURL(words.site), style: TextButton.styleFrom(minimumSize: const Size(48, 36), tapTargetSize: MaterialTapTargetSize.shrinkWrap), child: Text("365orthodoxy.com", style: TextStyle(color: look.site, fontSize: 11, letterSpacing: 1.1))),
            ])
          )))),
    ]);
  }

  /// Says whose sunrise and sunset these are, and opens the list of places.
  Widget _buildPlaceButton() {
    return TextButton(
      onPressed: () => _setPicking(!isPickingPlace),
      style: TextButton.styleFrom(foregroundColor: look.quote, minimumSize: const Size(48, 36), padding: const EdgeInsets.symmetric(horizontal: 12), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.place_outlined, size: 15), const SizedBox(width: 4),
        Text(words.isEnglish ? place.english : place.name, style: const TextStyle(fontFamily: 'GFSDidot', fontSize: 14, fontWeight: FontWeight.bold)),
        Icon(isPickingPlace ? Icons.expand_less : Icons.expand_more, size: 18),
      ]),
    );
  }

  Widget _buildPlaceList() {
    return Column(children: [
      Container(margin: const EdgeInsets.symmetric(vertical: 8), height: 42, decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: look.gold.withOpacity(0.8), width: 1.5)),
        child: TextField(key: const ValueKey('place'), style: TextStyle(color: look.on(Colors.white), fontSize: 14), onChanged: (query) => setState(() => placeResults = Place.search(query, english: words.isEnglish)),
          decoration: InputDecoration(hintText: words.place, hintStyle: TextStyle(color: look.on(Colors.white38)), prefixIcon: Icon(Icons.place_outlined, color: look.on(Colors.white38), size: 18), filled: true, fillColor: Colors.white.withOpacity(0.05), border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)))),
      Divider(color: look.line(Colors.white24), height: 1),
      Expanded(child: placeResults.isEmpty
        ? Center(child: Text(words.noPlace, textAlign: TextAlign.center, style: TextStyle(color: look.on(Colors.white54), fontSize: 13)))
        : ListView.separated(padding: EdgeInsets.zero, itemCount: placeResults.length,
            separatorBuilder: (context, index) => Divider(color: look.line(Colors.white12), height: 1),
            itemBuilder: (context, index) {
              final item = placeResults[index];
              final chosen = item == place;
              return ListTile(dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 8), onTap: () => _choosePlace(item),
                title: Text(words.isEnglish ? item.english : item.name, style: TextStyle(color: chosen ? look.quote : look.on(Colors.white), fontSize: 16, fontWeight: chosen ? FontWeight.bold : FontWeight.normal)),
                trailing: chosen ? Icon(Icons.check, color: look.gold, size: 18) : null);
            })),
    ]);
  }

  Widget _buildSearchResultsList() {
    return ListView.separated(controller: _scrollController, padding: const EdgeInsets.only(top: 10), itemCount: searchResultsList.length,
      separatorBuilder: (context, index) => Divider(color: look.line(Colors.white12), height: 1),
      itemBuilder: (context, index) {
        final item = searchResultsList[index];
        return ListTile(dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 8), title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(item['display_date'], style: TextStyle(color: look.gold.withOpacity(0.8), fontSize: 10, fontWeight: FontWeight.bold)),
            const Spacer(),
            _buildReminderButton(item, look.on(Colors.white38)),
          ]),
          _buildTitle(item, 16, 12, shortNames(item), align: TextAlign.start),
        ]), onTap: () => setState(() { selectedResult = Map.from(item); }));
      });
  }

  /// Who celebrates in large letters with the feast under it, or the other way round (see [namesLead]).
  Widget _buildTitle(Map<String, dynamic>? item, double large, double small, String names, {bool wrap = false, bool oneRow = false, bool countLeft = false, List<Shadow>? shadows, TextAlign align = TextAlign.center}) {
    final String saint = item?['saint'] ?? '';
    final bool lead = namesLead(item);
    final int left = countLeft ? namesLeft(item, names) : 0;
    // Names, then how many more a tap shows: small, gold and underlined, so that it is seen to open
    Text who(String text, TextStyle style) => Text.rich(TextSpan(text: left > 0 ? '$text ' : text, children: [
      if (left > 0) TextSpan(text: words.more(left), style: TextStyle(color: look.quote, fontSize: small, fontWeight: FontWeight.normal, decoration: TextDecoration.underline, decorationColor: look.gold)),
    ]), textAlign: align, style: style);
    final titleStyle = TextStyle(fontSize: lead ? large : large * 0.8, color: look.on(Colors.white), fontWeight: FontWeight.bold, height: 1.15, shadows: shadows);
    final title = lead ? who(wrap || oneRow ? names : inTwoLines(names), titleStyle) : Text(saint, textAlign: align, style: titleStyle);
    final underStyle = TextStyle(fontSize: small, color: look.on(Colors.white70), height: 1.15, shadows: shadows);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: align == TextAlign.center ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
      if (lead && !wrap) FittedBox(fit: BoxFit.scaleDown, child: title) else title,
      if (names.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: lead ? Text(saint, textAlign: align, style: underStyle) : who(names, underStyle)),
    ]);
  }

  Widget _buildSelectionView() {
    final names = namesOf(selectedResult).join(', '); // many names are a little smaller, so that the quote fits too
    // A long text scrolls; the row with the translation, copy and share stays in view under it
    return Column(children: [
      Expanded(child: SingleChildScrollView(padding: const EdgeInsets.only(top: 10), child: Column(children: [
      // With the year: the calendar opens any from 2024 to four years ahead. Random quotes have no date.
      SelectableText(selectedResult!['display_date'] == null ? "" : "${selectedResult!['display_date']} ${(selectedResult!['date'] as String).substring(0, 4)}", textAlign: TextAlign.center, style: TextStyle(color: look.gold, fontSize: 11, fontWeight: FontWeight.bold)),
      _buildTitle(selectedResult, names.length > 34 ? 17 : 21, 14, names, wrap: true),
      Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 5), child: Text(_shownText(selectedResult, showModernSearch), textAlign: TextAlign.center, style: TextStyle(color: look.quote, fontStyle: FontStyle.italic, fontSize: 18, height: 1.2))),
      if (selectedResult!['reference'] != null) Text(selectedResult!['reference'], style: TextStyle(color: look.on(Colors.white38), fontSize: 11), textAlign: TextAlign.center),
      ]))),
      const SizedBox(height: 4),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _buildCustomSwitch(showModernSearch, (v) => setState(() => showModernSearch = v), label: words.translation, withBorder: true),
        const SizedBox(width: 8),
        _buildReminderButton(selectedResult, look.on(Colors.white70)),
        IconButton(style: _rowButton, icon: Icon(Icons.copy, semanticLabel: words.copy, color: look.on(Colors.white70), size: 18), onPressed: () => Clipboard.setData(ClipboardData(text: _textToSend(selectedResult, showModernSearch)))),
        _buildShareButton(selectedResult, showModernSearch, size: 18, style: _rowButton),
      ]),
    ]);
  }

  Widget _buildCustomSwitch(bool value, Function(bool) onChanged, {String? label, bool withBorder = false}) {
    return Semantics(label: label == null ? words.translation : null, toggled: value, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => onChanged(!value), child: SizedBox(height: 40, child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
      if (label != null) Padding(padding: const EdgeInsets.only(right: 8), child: Text(label, style: TextStyle(color: look.on(Colors.white70), fontSize: 14))),
      Container(width: 48, height: 26, padding: const EdgeInsets.all(3), decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: withBorder ? look.gold.withOpacity(0.6) : look.line(Colors.white30), width: 1.5), color: look.track(value)),
        child: AnimatedAlign(duration: const Duration(milliseconds: 250), curve: Curves.easeInOut, alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(width: 18, height: 18, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)))),
    ]))));
  }
}

class GlassWidget extends StatelessWidget {
  final Widget child; final double width, height, radius; final bool isLight; final Look look;
  const GlassWidget({super.key, required this.child, required this.width, required this.height, this.radius = 28, this.isLight = false, this.look = const Look(0)});
  @override
  Widget build(BuildContext context) {
    final double horizontalPadding = width * 0.06;
    final double verticalPadding = width * 0.045;
    final double blurSigma = width * 0.07;

    return Container(
      width: width, height: height, 
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius), 
        // 3️⃣ REFINED SHADOW PHYSICS (Grounded depth)
        boxShadow: [
          BoxShadow(
            color: look.shadow(isLight ? 0.18 : 0.28),
            blurRadius: width * 0.10,
            spreadRadius: -width * 0.02,
            offset: Offset(0, width * 0.06),
          )
        ]
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius), 
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            color: isLight ? look.glassLow : look.glass,
            child: Stack(
              children: [
                if (!isLight)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(radius),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft, end: Alignment.bottomRight,
                            stops: const [0.0, 0.3, 0.7, 1.0],
                            colors: [Colors.white.withOpacity(0.18), look.clear, look.clear, look.shade(0.08)],
                          ),
                        ),
                      ),
                    ),
                  ),

                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(radius),
                        // 2️⃣ PROPORTIONAL BORDER THICKNESS
                        border: Border.all(color: look.edge(isLight ? 0.25 : 0.15), width: width * 0.0035),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter, end: Alignment.bottomCenter,
                          stops: const [0.0, 0.15, 0.6, 1.0],
                          colors: [Colors.white.withOpacity(isLight ? 0.35 : 0.25), Colors.white.withOpacity(isLight ? 0.12 : 0.08), look.clear, look.shade(0.06)],
                        ),
                      ),
                    ),
                  ),
                ),

                Padding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: verticalPadding),
                  child: child,
                ),
              ],
            ),
          ),
        )
      )
    );
  }
}

// Backdrop for standalone mobile builds: the glass cards blur whatever sits
// behind them, which on web is the host page — here it's this gradient + orbs.
class MobileBackground extends StatelessWidget {
  const MobileBackground({super.key});

  Widget _orb(Alignment alignment, Color color, double size) {
    return Align(
      alignment: alignment,
      child: Container(
        width: size, height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withOpacity(0.0)]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final double s = constraints.biggest.shortestSide;
      return DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFF141A28), Color(0xFF0E1220), Color(0xFF070910)],
          ),
        ),
        child: Stack(children: [
          _orb(const Alignment(-1.2, -0.9), const Color(0xFFD4AF37).withOpacity(0.26), s * 1.1),
          _orb(const Alignment(1.3, -0.2), const Color(0xFF2E4A8F).withOpacity(0.30), s * 1.2),
          _orb(const Alignment(-0.8, 1.2), const Color(0xFF5A3E1B).withOpacity(0.32), s * 1.0),
          _orb(const Alignment(0.9, 1.1), const Color(0xFFF7E29F).withOpacity(0.12), s * 0.8),
        ]),
      );
    });
  }
}

class AstroEngine {
  static double degToRad(double d) => d * pi / 180;
  static double radToDeg(double r) => r * 180 / pi;

  /// UTC offset in Greece at noon of [day], so clock-change days get the new time.
  static Duration greekUtcOffset(DateTime day) =>
      tz.TZDateTime(tz.getLocation('Europe/Athens'), day.year, day.month, day.day, 12).timeZoneOffset;

  /// Sunrise and sunset at [place], in Greek time wherever the visitor is.
  static Map<String, String> sunTimes(DateTime day, Place place) =>
      getSunTimes(day, place.lat, place.lon, greekUtcOffset(day));

  /// NOAA's solar equations, solved at the moment of the event itself and rounded to the minute.
  static Map<String, String> getSunTimes(DateTime date, double lat, double lon, Duration utcOffset) {
    final double midnight = DateTime.utc(date.year, date.month, date.day).difference(DateTime.utc(2000, 1, 1, 12)).inMinutes / 1440;
    String event(int side) {
      double minutes = 720 - 4 * lon; // UTC minutes of the day
      for (var i = 0; i < 5; i++) {
        final double t = (midnight + minutes / 1440) / 36525;
        final double l0 = (280.46646 + t * 36000.76983) % 360, m = degToRad(357.52911 + t * 35999.05029), e = 0.016708634 - t * 0.000042037;
        final double centre = sin(m) * (1.914602 - t * 0.004817) + sin(2 * m) * 0.019993 + sin(3 * m) * 0.000289;
        final double node = degToRad(125.04 - 1934.136 * t), l = degToRad(l0 + centre - 0.00569 - 0.00478 * sin(node));
        final double tilt = degToRad(23.4392911 - t * 0.0130042 + 0.00256 * cos(node)), declination = asin(sin(tilt) * sin(l));
        final double y = pow(tan(tilt / 2), 2).toDouble(), l0r = degToRad(l0);
        final double equation = 4 * radToDeg(y * sin(2 * l0r) - 2 * e * sin(m) + 4 * e * y * sin(m) * cos(2 * l0r) - 0.5 * y * y * sin(4 * l0r) - 1.25 * e * e * sin(2 * m));
        // 90.833 degrees: refraction at the horizon and the sun's own radius
        final double cosH = cos(degToRad(90.833)) / (cos(degToRad(lat)) * cos(declination)) - tan(degToRad(lat)) * tan(declination);
        if (cosH.abs() > 1) return "--:--";
        minutes = 720 - 4 * lon - equation + side * 4 * radToDeg(acos(cosH));
      }
      final int local = (minutes + utcOffset.inMinutes).round() % 1440;
      return "${(local ~/ 60).toString().padLeft(2, '0')}:${(local % 60).toString().padLeft(2, '0')}";
    }
    return {'sunrise': event(-1), 'sunset': event(1)};
  }

  static String getMoonPhaseIcon(DateTime date) {
    double diff = date.difference(DateTime(2000, 1, 6, 18, 14)).inSeconds / 86400.0;
    double p = (diff % 29.53059) / 29.53059;
    if (p < 0.06) return "🌑"; if (p < 0.20) return "🌒"; if (p < 0.30) return "🌓"; if (p < 0.45) return "🌔";
    if (p < 0.55) return "🌕"; if (p < 0.70) return "🌖"; if (p < 0.80) return "🌗"; if (p < 0.94) return "🌘";
    return "🌑";
  }
}