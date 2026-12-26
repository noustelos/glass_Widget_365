import 'dart:ui';

/// The widget's colours: white and gold on a dark background, wine red on a
/// light one. [day] goes from 0 (dark look) to 1 (light look), so that the
/// change can be gradual.
class Look {
  final double day;
  const Look(this.day);

  static const Color _ink = Color(0xFF3A0C15);

  Color _mix(Color night, Color light) => Color.lerp(night, light, day)!;

  /// Words and icons: [night] is a white of the dark look; the fainter ones
  /// are a little stronger in wine red, so that they stay easy to read.
  Color on(Color night) => _mix(night, _ink.withOpacity(night.opacity >= 0.99 ? 1 : 0.6 + 0.34 * night.opacity));

  /// Thin lines and borders.
  Color line(Color night) => _mix(night, _ink.withOpacity(night.opacity));

  Color get gold => _mix(const Color(0xFFD4AF37), const Color(0xFF8A4B08));
  Color get quote => _mix(const Color(0xFFF7E29F), const Color(0xFF7D1D2D));

  /// The site's name at the foot of the panel.
  Color get site => _mix(const Color(0xFFC5A059).withOpacity(0.7), const Color(0xFF8A4B08));

  /// The translation switch.
  Color track(bool on) => _mix(on ? const Color(0x26FFFFFF) : const Color(0x61000000), on ? const Color(0xFF7D1D2D) : _ink.withOpacity(0.28));

  /// The glass of a card.
  Color get glass => _mix(const Color(0x0BFFFFFF), const Color(0x80FFFFFF));
  Color get glassLow => _mix(const Color(0x24FFFFFF), const Color(0x99FFFFFF));
  Color edge(double night) => Color.fromRGBO(255, 255, 255, lerpDouble(night, 0.8, day)!);
  Color shade(double night) => Color.fromRGBO(0, 0, 0, night * (1 - day));
  Color shadow(double night) => _mix(Color.fromRGBO(0, 0, 0, night), const Color(0xFF7A3A1C).withOpacity(night * 0.4));

  /// Where the glass's sheen ends. Transparent black, unseen on a dark background, would leave grey stains on a light one.
  Color get clear => _mix(const Color(0x00000000), const Color(0x00FFFFFF));

  List<Shadow> get engraved => [
    Shadow(color: Color.fromRGBO(255, 255, 255, 0.2 + 0.3 * day), offset: const Offset(0, 0.5), blurRadius: 0.5),
    Shadow(color: shade(0.6), offset: const Offset(0, -1.0), blurRadius: 1.0),
  ];
}
