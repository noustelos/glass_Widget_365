import 'greek_search.dart';
import 'latin_search.dart';

/// A place whose sunrise and sunset the widget can show. All of them keep the
/// same clock (Greece and Cyprus), so one UTC offset serves the whole list.
class Place {
  final String name;
  final double lat, lon;

  /// Other words people may look for: the main town, the island group, the region.
  final String also;
  const Place(this.name, this.lat, this.lon, [this.also = '']);

  /// The place with this [name], or Athens.
  static Place named(String? name) => places.firstWhere((p) => p.name == name, orElse: () => places.first);

  /// The name in English: the usual one, otherwise the Greek one in Latin letters.
  String get english => _inEnglish[name] ?? toLatin(name);

  /// Places with a word that starts with [query], whatever the accents or,
  /// in English, the spelling.
  static List<Place> search(String query, {bool english = false}) {
    final wanted = normalizeGreek(query.trim());
    if (english && !RegExp('[Α-Ω]').hasMatch(wanted)) {
      final typed = query.trim().toLowerCase();
      return placesInEnglish.where((p) {
        final words = [p.english, for (final w in p.also.split(' ')) _inEnglish[w] ?? ''].join(' ').toLowerCase();
        return typed.isEmpty || ' $words'.contains(' $typed') || soundsLike('${p.name} ${p.also}', typed);
      }).toList();
    }
    return places.where((p) => ' ${normalizeGreek('${p.name} ${p.also}')}'.contains(' $wanted')).toList();
  }
}

/// Athens first, the rest in alphabetical order. Coordinates from GeoNames.
const List<Place> places = [
  Place('Αθήνα', 37.984, 23.728, 'Αττική Πειραιάς'),
  Place('Άγιον Όρος', 40.257, 24.245, 'Καρυές'),
  Place('Άγιος Νικόλαος', 35.191, 25.715, 'Κρήτη Λασίθι'),
  Place('Αγρίνιο', 38.621, 21.408, 'Αιτωλοακαρνανία'),
  Place('Αίγινα', 37.747, 23.427),
  Place('Αλεξανδρούπολη', 40.850, 25.876, 'Έβρος'),
  Place('Αμοργός', 36.847, 25.898, 'Κυκλάδες'),
  Place('Άμφισσα', 38.528, 22.377, 'Φωκίδα'),
  Place('Άνδρος', 37.837, 24.937, 'Κυκλάδες'),
  Place('Άρτα', 39.160, 20.986),
  Place('Αστυπάλαια', 36.550, 26.350, 'Δωδεκάνησα'),
  Place('Βέροια', 40.524, 22.202, 'Ημαθία'),
  Place('Βόλος', 39.369, 22.948, 'Μαγνησία Πήλιο'),
  Place('Γρεβενά', 40.085, 21.427),
  Place('Δράμα', 41.153, 24.147),
  Place('Έδεσσα', 40.803, 22.048, 'Πέλλα'),
  Place('Ζάκυνθος', 37.780, 20.896),
  Place('Ηγουμενίτσα', 39.503, 20.267, 'Θεσπρωτία'),
  Place('Ηράκλειο', 35.328, 25.143, 'Κρήτη'),
  Place('Θάσος', 40.778, 24.709),
  Place('Θεσσαλονίκη', 40.641, 22.935),
  Place('Ιθάκη', 38.364, 20.718),
  Place('Ικαρία', 37.599, 26.170),
  Place('Ίος', 36.723, 25.282, 'Κυκλάδες'),
  Place('Ιωάννινα', 39.663, 20.852, 'Γιάννενα'),
  Place('Καβάλα', 40.940, 24.407),
  Place('Καλαμάτα', 37.039, 22.113, 'Μεσσηνία'),
  Place('Καλαμπάκα', 39.704, 21.627, 'Μετέωρα'),
  Place('Κάλυμνος', 36.950, 26.984, 'Δωδεκάνησα'),
  Place('Καρδίτσα', 39.365, 21.922),
  Place('Κάρπαθος', 35.507, 27.213, 'Δωδεκάνησα'),
  Place('Καρπενήσι', 38.912, 21.798, 'Ευρυτανία'),
  Place('Καστελλόριζο', 36.143, 29.582, 'Μεγίστη Δωδεκάνησα'),
  Place('Καστοριά', 40.522, 21.263),
  Place('Κατερίνη', 40.270, 22.506, 'Πιερία'),
  Place('Κέα', 37.633, 24.350, 'Τζια Κυκλάδες'),
  Place('Κέρκυρα', 39.624, 19.920),
  Place('Κεφαλονιά', 38.181, 20.489, 'Αργοστόλι Κεφαλληνία'),
  Place('Κιλκίς', 40.993, 22.874),
  Place('Κοζάνη', 40.299, 21.790),
  Place('Κομοτηνή', 41.118, 25.406, 'Ροδόπη'),
  Place('Κόρινθος', 37.940, 22.951),
  Place('Κύθηρα', 36.150, 22.990),
  Place('Κύμη', 38.635, 24.103, 'Εύβοια'),
  Place('Κως', 36.893, 27.288, 'Δωδεκάνησα'),
  Place('Λαμία', 38.899, 22.433, 'Φθιώτιδα'),
  Place('Λάρισα', 39.628, 22.421),
  Place('Λάρνακα', 34.922, 33.628, 'Κύπρος'),
  Place('Λεμεσός', 34.684, 33.038, 'Κύπρος'),
  Place('Λέρος', 37.147, 26.843, 'Δωδεκάνησα'),
  Place('Λέσβος', 39.108, 26.555, 'Μυτιλήνη'),
  Place('Λευκάδα', 38.830, 20.704),
  Place('Λευκωσία', 35.173, 33.354, 'Κύπρος'),
  Place('Λήμνος', 39.942, 25.243),
  Place('Λιβαδειά', 38.436, 22.877, 'Βοιωτία'),
  Place('Μεσολόγγι', 38.371, 21.432, 'Αιτωλοακαρνανία'),
  Place('Μήλος', 36.745, 24.427, 'Κυκλάδες'),
  Place('Μονεμβασιά', 36.688, 23.056, 'Λακωνία'),
  Place('Μύκονος', 37.445, 25.329, 'Κυκλάδες'),
  Place('Νάξος', 37.106, 25.376, 'Κυκλάδες'),
  Place('Ναύπλιο', 37.569, 22.807, 'Αργολίδα Άργος'),
  Place('Ξάνθη', 41.135, 24.888),
  Place('Ορεστιάδα', 41.503, 26.530, 'Έβρος'),
  Place('Πάρος', 37.083, 25.150, 'Κυκλάδες'),
  Place('Πάτμος', 37.309, 26.547, 'Δωδεκάνησα'),
  Place('Πάτρα', 38.246, 21.735, 'Αχαΐα'),
  Place('Πάφος', 34.777, 32.425, 'Κύπρος'),
  Place('Πολύγυρος', 40.377, 23.441, 'Χαλκιδική'),
  Place('Πρέβεζα', 38.956, 20.750),
  Place('Πύργος', 37.675, 21.441, 'Ηλεία'),
  Place('Ρέθυμνο', 35.366, 24.482, 'Κρήτη'),
  Place('Ρόδος', 36.436, 28.222, 'Δωδεκάνησα'),
  Place('Σαμοθράκη', 40.473, 25.522),
  Place('Σάμος', 37.754, 26.977),
  Place('Σαντορίνη', 36.406, 25.457, 'Θήρα Κυκλάδες'),
  Place('Σέριφος', 37.154, 24.506, 'Κυκλάδες'),
  Place('Σέρρες', 41.085, 23.548),
  Place('Σητεία', 35.208, 26.105, 'Κρήτη'),
  Place('Σίφνος', 36.974, 24.704, 'Κυκλάδες'),
  Place('Σκιάθος', 39.162, 23.491, 'Σποράδες'),
  Place('Σκόπελος', 39.121, 23.727, 'Σποράδες'),
  Place('Σκύρος', 38.904, 24.563, 'Σποράδες'),
  Place('Σπάρτη', 37.074, 22.430, 'Λακωνία'),
  Place('Σπέτσες', 37.262, 23.159),
  Place('Σύρος', 37.445, 24.943, 'Ερμούπολη Κυκλάδες'),
  Place('Τήνος', 37.538, 25.163, 'Κυκλάδες'),
  Place('Τρίκαλα', 39.555, 21.768),
  Place('Τρίπολη', 37.510, 22.379, 'Αρκαδία'),
  Place('Ύδρα', 37.350, 23.466),
  Place('Φλώρινα', 40.782, 21.410),
  Place('Χαλκίδα', 38.464, 23.603, 'Εύβοια'),
  Place('Χανιά', 35.511, 24.029, 'Κρήτη'),
  Place('Χίος', 38.369, 26.137),
];

/// Athens first, the rest in English alphabetical order.
final List<Place> placesInEnglish = [places.first, ...places.skip(1).toList()..sort((a, b) => a.english.compareTo(b.english))];

/// Usual English names, of the places and of the words people may look for.
const Map<String, String> _inEnglish = {
  'Αθήνα': 'Athens',
  'Άγιον Όρος': 'Mount Athos',
  'Άγιος Νικόλαος': 'Agios Nikolaos',
  'Αλεξανδρούπολη': 'Alexandroupoli',
  'Βέροια': 'Veria',
  'Ζάκυνθος': 'Zakynthos',
  'Ηράκλειο': 'Heraklion',
  'Θεσσαλονίκη': 'Thessaloniki',
  'Ιθάκη': 'Ithaca',
  'Ιωάννινα': 'Ioannina',
  'Κέρκυρα': 'Corfu',
  'Κεφαλονιά': 'Kefalonia',
  'Κόρινθος': 'Corinth',
  'Κύθηρα': 'Kythira',
  'Κως': 'Kos',
  'Λάρνακα': 'Larnaca',
  'Λεμεσός': 'Limassol',
  'Λέσβος': 'Lesbos',
  'Λευκάδα': 'Lefkada',
  'Λευκωσία': 'Nicosia',
  'Μεσολόγγι': 'Messolonghi',
  'Πάτρα': 'Patras',
  'Πάφος': 'Paphos',
  'Ρόδος': 'Rhodes',
  'Σαντορίνη': 'Santorini',
  'Σέρρες': 'Serres',
  'Σητεία': 'Sitia',
  'Σπάρτη': 'Sparta',
  'Χαλκίδα': 'Chalkida',
  'Χανιά': 'Chania',
  'Χίος': 'Chios',
  'Τρίπολη': 'Tripoli',
  'Ύδρα': 'Hydra',
  'Σύρος': 'Syros',
  'Εύβοια': 'Euboea Evia',
  'Κρήτη': 'Crete',
  'Κύπρος': 'Cyprus',
  'Κυκλάδες': 'Cyclades',
  'Δωδεκάνησα': 'Dodecanese',
  'Σποράδες': 'Sporades',
  'Αττική': 'Attica',
  'Πειραιάς': 'Piraeus',
  'Χαλκιδική': 'Halkidiki',
  'Θήρα': 'Thera',
  'Πήλιο': 'Pelion',
  'Λακωνία': 'Laconia',
  'Αρκαδία': 'Arcadia',
  'Άργος': 'Argos',
};
