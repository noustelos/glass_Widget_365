import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:ui';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:math';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'church_calendar.dart';
import 'greek_search.dart';

final FlutterLocalNotificationsPlugin notificationsPlugin = FlutterLocalNotificationsPlugin();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  initializeDateFormatting('el_GR', null).then((_) {
    runApp(const OrthodoxyApp());
  });
}

class OrthodoxyApp extends StatelessWidget {
  final DateTime Function() clock;
  const OrthodoxyApp({super.key, this.clock = DateTime.now});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue, 
        fontFamily: 'GFSDidot',
        canvasColor: Colors.transparent,
        scaffoldBackgroundColor: Colors.transparent,
      ),
      home: OrthodoxyHomePage(clock: clock),
    );
  }
}

class OrthodoxyHomePage extends StatefulWidget {
  /// Source of the current time; tests replace it to check specific days.
  final DateTime Function() clock;
  const OrthodoxyHomePage({super.key, this.clock = DateTime.now});
  @override
  State<OrthodoxyHomePage> createState() => _OrthodoxyHomePageState();
}

class _OrthodoxyHomePageState extends State<OrthodoxyHomePage> {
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

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  ChurchCalendar? _calendar;
  List<Map<String, dynamic>> upcomingFeasts = [];
  List<dynamic> extraQuotesData = [];
  String sunrise = "--:--", sunset = "--:--", moonIcon = "🌑", formattedDate = "";
  bool isAwayFromAthens = false;
  final Color primaryGold = const Color(0xFFD4AF37), lightGold = const Color(0xFFF7E29F);

  @override
  void initState() {
    super.initState();
    _initPrefs();
    _initializeNotifications();
    _calculateAstroData();
    loadAllDataSources();
  }

  Future<void> _initPrefs() async {
    _prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _scheduledDates = _prefs!.getKeys();
    });
  }

  Future<void> _initializeNotifications() async {
    tz.initializeTimeZones();
    const AndroidInitializationSettings androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings iosSettings = DarwinInitializationSettings();
    const InitializationSettings settings = InitializationSettings(android: androidSettings, iOS: iosSettings);
    await notificationsPlugin.initialize(settings);
  }

  void _calculateAstroData() {
    final now = widget.clock();
    final times = AstroEngine.athensSunTimes(now);
    setState(() {
      isAwayFromAthens = now.timeZoneOffset != tz.TZDateTime.from(now, tz.getLocation('Europe/Athens')).timeZoneOffset;
      sunrise = times['sunrise']!; sunset = times['sunset']!;
      moonIcon = AstroEngine.getMoonPhaseIcon(now);
      formattedDate = DateFormat('EEEE, d MMMM yyyy', 'el_GR').format(now);
    });
  }

  List<Shadow> get laserEngravedShadows => [
    Shadow(color: Colors.white.withOpacity(0.2), offset: const Offset(0, 0.5), blurRadius: 0.5),
    Shadow(color: Colors.black.withOpacity(0.6), offset: const Offset(0, -1.0), blurRadius: 1.0),
  ];

  void _advancedSearch(String query) {
    setState(() { selectedResult = null; searchResultsList = searchSaints(upcomingFeasts, query); });
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context, initialDate: widget.clock(), firstDate: DateTime(2024), lastDate: DateTime(2030, 12, 31),
      builder: (context, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: ColorScheme.dark(primary: primaryGold, onPrimary: Colors.black, surface: const Color(0xFF1A1A1A)),
          dialogTheme: DialogTheme(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
        ),
        child: Center(child: SizedBox(width: 340, child: child!)),
      ),
    );
    if (picked != null) {
      final result = _calendar?.entryFor(picked);
      if (result != null) { setState(() { selectedResult = result; _searchController.clear(); searchResultsList = []; }); }
    }
  }

  /// 09:00 on the day before the feast.
  static DateTime _reminderTime(DateTime feast) => DateTime(feast.year, feast.month, feast.day - 1, 9);

  /// Date of the feast's next occurrence that can still be reminded about,
  /// or null for items that are not feasts (random quotes).
  DateTime? _reminderFeastDate(Map<String, dynamic>? item) {
    final calendar = _calendar;
    if (calendar == null || item == null || item['id'] == null) return null;
    final now = widget.clock();
    DateTime next(DateTime from) =>
        DateTime.parse(calendar.upcoming(from).firstWhere((e) => e['id'] == item['id'])['date']);
    final feast = next(now);
    return _reminderTime(feast).isAfter(now) ? feast : next(DateTime(feast.year, feast.month, feast.day + 1));
  }

  Future<void> _scheduleReminder(Map<String, dynamic>? item) async {
    final feast = _reminderFeastDate(item);
    if (feast == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final String key = dateKey(feast);
    if (_scheduledDates.contains(key)) {
      await _prefs?.remove(key);
      if (!mounted) return;
      setState(() { _scheduledDates.remove(key); });
      messenger.showSnackBar(const SnackBar(content: Text("Η υπενθύμιση ακυρώθηκε.")));
    } else {
      await notificationsPlugin.zonedSchedule(int.parse(key.replaceAll('-', '')), "Υπενθύμιση", "Αύριο εορτάζει ο ${item!['saint']}", tz.TZDateTime.from(_reminderTime(feast), tz.local),
        const NotificationDetails(android: AndroidNotificationDetails('saint_channel', 'Reminders', importance: Importance.max, priority: Priority.high), iOS: DarwinNotificationDetails()),
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime, androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle);
      await _prefs?.setBool(key, true);
      if (!mounted) return;
      setState(() { _scheduledDates.add(key); });
      final String when = DateFormat('d MMMM yyyy', 'el_GR').format(feast);
      messenger.showSnackBar(SnackBar(backgroundColor: primaryGold, content: Text("Η υπενθύμιση αποθηκεύτηκε για την εορτή στις $when.", style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold))));
    }
  }

  /// Bell button, or nothing where a reminder cannot work: notifications are
  /// never delivered on web, and random quotes have no feast date.
  Widget _buildReminderButton(Map<String, dynamic>? item, Color idleColor) {
    final feast = kIsWeb ? null : _reminderFeastDate(item);
    if (feast == null) return const SizedBox.shrink();
    final bool isScheduled = _scheduledDates.contains(dateKey(feast));
    return IconButton(icon: Icon(isScheduled ? Icons.notifications_active : Icons.notifications_active_outlined, color: isScheduled ? primaryGold : idleColor, size: 18), onPressed: () => _scheduleReminder(item));
  }

  Future<void> loadAllDataSources() async {
    Future<List<dynamic>> load(String name) async => json.decode(await rootBundle.loadString('assets/data/$name.json')) as List<dynamic>;
    try {
      final months = await Future.wait(monthAssets.map(load));
      final calendar = ChurchCalendar(fixed: [for (final m in months) ...m], movable: await load('movable'));
      if (!mounted) return;
      final now = widget.clock();
      setState(() {
        _calendar = calendar;
        upcomingFeasts = calendar.upcoming(now);
        todayData = calendar.entryFor(now);
        tomorrowData = calendar.entryFor(DateTime(now.year, now.month, now.day + 1));
        isLoading = false;
      });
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

  void _getNewRandomQuote() {
    if (extraQuotesData.isEmpty) return;
    final random = Random();
    setState(() { _searchController.clear(); searchResultsList = []; selectedResult = Map.from(extraQuotesData[random.nextInt(extraQuotesData.length)]); });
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

  Widget _buildMainCard(double w, double h, double radius) {
    if (isLoading) return Center(child: CircularProgressIndicator(color: primaryGold));
    bool isMajorHoliday = tomorrowData != null && (tomorrowData!['priority'] ?? 0) >= 100;
    bool isUserReminder = tomorrowData != null && _scheduledDates.contains(tomorrowData!['date'].toString());

    return GlassWidget(
      width: w, height: h, radius: radius, 
      child: Column(children: [
        if (tomorrowData != null && (isMajorHoliday || isUserReminder))
          Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
            decoration: BoxDecoration(
              color: isUserReminder ? Colors.redAccent.withOpacity(0.15) : primaryGold.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isUserReminder ? Colors.redAccent.withOpacity(0.3) : primaryGold.withOpacity(0.3), width: 0.5),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(isUserReminder ? Icons.alarm_on : Icons.notification_important_rounded, color: isUserReminder ? Colors.redAccent : primaryGold, size: 14),
              const SizedBox(width: 6),
              Flexible(child: Text("Αύριο: ${tomorrowData!['saint']}", maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: isUserReminder ? Colors.white70 : lightGold, fontSize: 11, fontWeight: FontWeight.bold))),
            ]),
          ),
        Text(todayData?['display_date'] ?? "", style: TextStyle(color: primaryGold, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 1.4, shadows: laserEngravedShadows)),
        const SizedBox(height: 5),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          // 5️⃣ OPTICAL TYPOGRAPHY SCALING (Saint name)
          Flexible(child: Text(todayData?['saint'] ?? "", textAlign: TextAlign.center, style: TextStyle(fontSize: w * 0.055, color: Colors.white, fontWeight: FontWeight.bold, shadows: laserEngravedShadows))),
          if ((todayData?['wiki_url'] ?? '').isNotEmpty) IconButton(icon: const Icon(Icons.info_outline, color: Colors.white38, size: 16), onPressed: () => _launchURL(todayData?['wiki_url'])),
        ]),
        Divider(color: primaryGold.withOpacity(0.3), thickness: 0.5, indent: 60, endIndent: 60),
        // 5️⃣ OPTICAL TYPOGRAPHY SCALING (Quote) — shrinks only when the space left is too small
        Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: w * 0.88, child: Text(showModernMain ? (todayData?['translation'] ?? "") : (todayData?['quote'] ?? ""), textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: w * 0.05, fontStyle: FontStyle.italic, color: lightGold, height: 1.2, shadows: laserEngravedShadows)))))),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const SizedBox(width: 40),
          Flexible(child: Text(todayData?['reference'] ?? "", textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white38, fontSize: 11))),
          // 7️⃣ ANIMATED ICON POLISH
          IconButton(
            onPressed: () => setState(() => isMicroDrawerOpen = !isMicroDrawerOpen),
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
              child: Icon(
                isMicroDrawerOpen ? Icons.keyboard_arrow_up : Icons.menu,
                key: ValueKey(isMicroDrawerOpen),
                color: Colors.white70,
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
      height: w * 0.18, width: w, radius: radius, isLight: true, 
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _buildCustomSwitch(showModernMain, (v) => setState(() => showModernMain = v)),
        IconButton(icon: const Icon(Icons.share, color: Colors.white70, size: 20), onPressed: () => Share.share("${todayData?['quote']}\n${todayData?['reference']}")),
        IconButton(icon: const Icon(Icons.copy, color: Colors.white70, size: 20), onPressed: () => Clipboard.setData(ClipboardData(text: "${todayData?['quote']}\n${todayData?['reference']}"))),
        IconButton(icon: const Icon(Icons.grid_view_rounded, color: Colors.white, size: 22), onPressed: () => setState(() { isMicroDrawerOpen = false; isMacroDrawerOpen = true; })),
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
            width: w, height: h, radius: radius, 
            child: Column(children: [
              Text(formattedDate, style: const TextStyle(color: Colors.white54, fontSize: 12)),
              const SizedBox(height: 5),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.wb_sunny_outlined, color: primaryGold, size: 14), const SizedBox(width: 4),
                Text(sunrise, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                const SizedBox(width: 15), Text(moonIcon, style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 15), Text(sunset, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                // The times are Athens time, so say it where the clock differs.
                if (isAwayFromAthens) ...[const SizedBox(width: 8), const Text('Αθήνα', style: TextStyle(color: Colors.white54, fontSize: 11))],
              ]),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                IconButton(icon: const Icon(Icons.calendar_month, color: Colors.white, size: 22), onPressed: () => _selectDate(context)),
                IconButton(icon: const Icon(Icons.close, color: Colors.white70, size: 18), onPressed: () => setState(() => isMacroDrawerOpen = false)),
                TextButton.icon(onPressed: _getNewRandomQuote, icon: Icon(Icons.auto_awesome, color: primaryGold, size: 18), label: const Text("Νέο", style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold))),
              ]),
              Container(margin: const EdgeInsets.symmetric(vertical: 8), height: 42, decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: primaryGold.withOpacity(0.8), width: 1.5)),
                child: TextField(controller: _searchController, style: const TextStyle(color: Colors.white, fontSize: 14), onChanged: _advancedSearch,
                  decoration: InputDecoration(hintText: "Αναζήτηση...", hintStyle: const TextStyle(color: Colors.white38), prefixIcon: const Icon(Icons.search, color: Colors.white38, size: 18), filled: true, fillColor: Colors.white.withOpacity(0.05), border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)))),
              const Divider(color: Colors.white24, height: 1),
              Expanded(child: (selectedResult == null && searchResultsList.isEmpty) ? const Center(child: Text("Αναζητήστε όνομα...", style: TextStyle(color: Colors.white24, fontSize: 13))) : (selectedResult != null) ? _buildSelectionView() : _buildSearchResultsList()),
              const SizedBox(height: 8),
              TextButton(onPressed: () => _launchURL("https://365orthodoxy.com"), child: Text("365orthodoxy.com", style: TextStyle(color: const Color(0xFFC5A059).withOpacity(0.7), fontSize: 11, letterSpacing: 1.1))),
            ])
          )))),
    ]);
  }

  Widget _buildSearchResultsList() {
    return ListView.separated(controller: _scrollController, padding: const EdgeInsets.only(top: 10), itemCount: searchResultsList.length,
      separatorBuilder: (context, index) => const Divider(color: Colors.white12, height: 1),
      itemBuilder: (context, index) {
        final item = searchResultsList[index];
        return ListTile(dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 8), title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SelectableText(item['display_date'], style: TextStyle(color: primaryGold.withOpacity(0.8), fontSize: 10, fontWeight: FontWeight.bold)),
            const Spacer(),
            _buildReminderButton(item, Colors.white38),
          ]),
          Text(item['saint'], style: const TextStyle(color: Colors.white, fontSize: 15)),
        ]), onTap: () => setState(() { selectedResult = Map.from(item); }));
      });
  }

  Widget _buildSelectionView() {
    return SingleChildScrollView(padding: const EdgeInsets.only(top: 10), child: Column(children: [
      SelectableText(selectedResult!['display_date'] ?? "", textAlign: TextAlign.center, style: TextStyle(color: primaryGold, fontSize: 11, fontWeight: FontWeight.bold)),
      Text(selectedResult!['saint'] ?? "", textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
      Padding(padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5), child: Text(showModernSearch ? (selectedResult!['translation'] ?? "") : (selectedResult!['quote'] ?? ""), textAlign: TextAlign.center, style: TextStyle(color: lightGold, fontStyle: FontStyle.italic, fontSize: 18, height: 1.2))),
      if (selectedResult!['reference'] != null) Text(selectedResult!['reference'], style: const TextStyle(color: Colors.white38, fontSize: 11), textAlign: TextAlign.center),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _buildReminderButton(selectedResult, Colors.white70),
        IconButton(icon: const Icon(Icons.copy, color: Colors.white70, size: 18), onPressed: () => Clipboard.setData(ClipboardData(text: "${selectedResult!['quote']}\n${selectedResult!['reference'] ?? ''}"))),
        IconButton(icon: const Icon(Icons.share, color: Colors.white70, size: 18), onPressed: () => Share.share("${selectedResult!['quote']}\n${selectedResult!['reference'] ?? ''}")),
      ]),
      const SizedBox(height: 8),
      _buildCustomSwitch(showModernSearch, (v) => setState(() => showModernSearch = v), withGlobe: true, withBorder: true),
    ]));
  }

  Widget _buildCustomSwitch(bool value, Function(bool) onChanged, {bool withGlobe = false, bool withBorder = false}) {
    return Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
      if (withGlobe) const Padding(padding: const EdgeInsets.only(right: 12), child: Icon(Icons.public, color: Colors.white54, size: 18)),
      GestureDetector(onTap: () => onChanged(!value), child: Container(width: 48, height: 26, padding: const EdgeInsets.all(3), decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: withBorder ? primaryGold.withOpacity(0.6) : Colors.white30, width: 1.5), color: value ? Colors.white.withOpacity(0.15) : Colors.black38),
        child: AnimatedAlign(duration: const Duration(milliseconds: 250), curve: Curves.easeInOut, alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(width: 18, height: 18, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white))))),
    ]);
  }
}

class GlassWidget extends StatelessWidget {
  final Widget child; final double width, height, radius; final bool isLight;
  const GlassWidget({super.key, required this.child, required this.width, required this.height, this.radius = 28, this.isLight = false});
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
            color: Colors.black.withOpacity(isLight ? 0.18 : 0.28),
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
            color: Colors.white.withOpacity(isLight ? 0.14 : 0.045),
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
                            colors: [Colors.white.withOpacity(0.18), Colors.transparent, Colors.transparent, Colors.black.withOpacity(0.08)],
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
                        border: Border.all(color: Colors.white.withOpacity(isLight ? 0.25 : 0.15), width: width * 0.0035),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter, end: Alignment.bottomCenter,
                          stops: const [0.0, 0.15, 0.6, 1.0],
                          colors: [Colors.white.withOpacity(isLight ? 0.35 : 0.25), Colors.white.withOpacity(isLight ? 0.12 : 0.08), Colors.transparent, Colors.black.withOpacity(0.06)],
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

  /// UTC offset in Athens at noon of [day], so clock-change days get the new time.
  static Duration athensUtcOffset(DateTime day) =>
      tz.TZDateTime(tz.getLocation('Europe/Athens'), day.year, day.month, day.day, 12).timeZoneOffset;

  /// Sunrise and sunset in Athens, in Athens time wherever the visitor is.
  static Map<String, String> athensSunTimes(DateTime day) =>
      getSunTimes(day, 37.98, 23.72, athensUtcOffset(day));

  static Map<String, String> getSunTimes(DateTime date, double lat, double lon, Duration utcOffset) {
    int dayOfYear = int.parse(DateFormat("D").format(date));
    double lngHour = lon / 15, tRise = dayOfYear + ((6 - lngHour) / 24), tSet = dayOfYear + ((18 - lngHour) / 24);
    double? calc(double t, bool isRise) {
      double M = (0.9856 * t) - 3.289, L = M + (1.916 * sin(degToRad(M))) + (0.020 * sin(2 * degToRad(M))) + 282.634;
      L = (L + 360) % 360; double RA = radToDeg(atan(0.91764 * tan(degToRad(L)))); RA = (RA + 360) % 360;
      double LQ = (L / 90).floor() * 90, RQ = (RA / 90).floor() * 90; RA = (RA + (LQ - RQ)) / 15;
      double sinDec = 0.39782 * sin(degToRad(L)), cosDec = cos(asin(sinDec));
      double cosH = (cos(degToRad(90.833)) - (sinDec * sin(degToRad(lat)))) / (cosDec * cos(degToRad(lat)));
      if (cosH > 1 || cosH < -1) return null;
      double H = (isRise ? 360 - radToDeg(acos(cosH)) : radToDeg(acos(cosH))) / 15;
      double UT = (H + RA - (0.06571 * t) - 6.622 - lngHour) % 24;
      return (UT < 0) ? UT + 24 : UT;
    }
    String fmt(double? ut) {
      if (ut == null) return "--:--";
      double lt = (ut + utcOffset.inMinutes / 60) % 24;
      return "${lt.floor().toString().padLeft(2, '0')}:${((lt - lt.floor()) * 60).floor().toString().padLeft(2, '0')}";
    }
    return {'sunrise': fmt(calc(tRise, true)), 'sunset': fmt(calc(tSet, false))};
  }
  static String getMoonPhaseIcon(DateTime date) {
    double diff = date.difference(DateTime(2000, 1, 6, 18, 14)).inSeconds / 86400.0;
    double p = (diff % 29.53059) / 29.53059;
    if (p < 0.06) return "🌑"; if (p < 0.20) return "🌒"; if (p < 0.30) return "🌓"; if (p < 0.45) return "🌔";
    if (p < 0.55) return "🌕"; if (p < 0.70) return "🌖"; if (p < 0.80) return "🌗"; if (p < 0.94) return "🌘";
    return "🌑";
  }
}