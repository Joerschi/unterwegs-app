import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

/// Farben und Schriften wie auf howeverto.me
class Brand {
  static const orange = Color(0xFFFF6138); // Links, Buttons
  static const orange2 = Color(0xFFFD7906); // Kicker
  static const ink = Color(0xFF0F1012); // Überschriften, Header
  static const grey = Color(0xFF8E8F9A); // Fliesstext
  static const light = Color(0xFFF4F5F6); // Flächen
  static const warm = Color(0xFFF0EEE8);

  /// Überschriften: kräftig, schmal, in Grossbuchstaben (wie „Unterwegs Sign“)
  static TextStyle headline(double size, {Color color = ink}) => GoogleFonts.robotoCondensed(
        fontSize: size,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.5,
        color: color,
      );

  /// Kleine orange Zeile über Überschriften („MOMENTE“)
  static TextStyle kicker({double size = 12}) => GoogleFonts.robotoCondensed(
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: 2.2,
        color: orange2,
      );

  static ThemeData theme(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: orange,
      brightness: b,
      primary: orange,
      onPrimary: Colors.white,
      secondary: orange2,
      surface: dark ? ink : Colors.white,
    );
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final text = GoogleFonts.openSansTextTheme(base.textTheme);
    return base.copyWith(
      scaffoldBackgroundColor: dark ? ink : light,
      textTheme: text.copyWith(
        titleLarge: GoogleFonts.robotoCondensed(textStyle: text.titleLarge, fontWeight: FontWeight.w800),
        titleMedium: GoogleFonts.robotoCondensed(textStyle: text.titleMedium, fontWeight: FontWeight.w700),
        titleSmall: GoogleFonts.robotoCondensed(textStyle: text.titleSmall, fontWeight: FontWeight.w700),
        headlineSmall: GoogleFonts.robotoCondensed(textStyle: text.headlineSmall, fontWeight: FontWeight.w800),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: ink,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: headline(22, color: Colors.white),
      ),
      cardTheme: CardThemeData(
        color: dark ? const Color(0xFF1A1B1E) : Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: ink,
        indicatorColor: orange,
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? Colors.white : Colors.white70)),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => GoogleFonts.robotoCondensed(
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
            color: s.contains(WidgetState.selected) ? Colors.white : Colors.white70)),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: orange,
        foregroundColor: Colors.white,
      ),
      chipTheme: base.chipTheme.copyWith(side: BorderSide.none),
    );
  }
}

/// Eigene Sticker im Stil der Webseite (assets/stickers/*.svg)
class Stickers {
  static const moods = ['mood_mega', 'mood_zwinker', 'mood_passt', 'mood_muede', 'mood_mies'];
  static const extras = ['peace', 'gipfel', 'kreuz', 'schuh', 'toeff', 'pass', 'helm51', 'ok', 'sonne', 'bass'];
  static const all = [...moods, ...extras];
  static const labels = {
    'mood_mega': 'Mega',
    'mood_zwinker': 'Zwinker',
    'mood_passt': 'Passt',
    'mood_muede': 'Müde',
    'mood_mies': 'Mies',
    'peace': 'Peace',
    'gipfel': 'Gipfel',
    'kreuz': 'Gipfelkreuz',
    'schuh': 'Wandern',
    'toeff': 'Töff',
    'pass': 'Pass',
    'helm51': 'Helm 51',
    'ok': 'Alles OK',
    'sonne': 'Gute Laune',
    'bass': 'Bass',
  };

  static bool isSticker(String s) => all.contains(s);
}

class Sticker extends StatelessWidget {
  final String name;
  final double size;
  const Sticker(this.name, {super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    if (!Stickers.isSticker(name)) {
      // ältere Einträge mit normalem Emoji
      return SizedBox(
        width: size,
        height: size,
        child: Center(child: Text(name, style: TextStyle(fontSize: size * 0.7))),
      );
    }
    return SvgPicture.asset('assets/stickers/$name.svg', width: size, height: size);
  }
}
