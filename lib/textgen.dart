import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import 'format.dart';
import 'models.dart';

/// Ortsnamen zu Koordinaten (OpenStreetMap / Nominatim).
class Places {
  static final Map<String, String?> _cache = {};

  static Future<String?> name(double lat, double lon, {int zoom = 14}) async {
    final key = '${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)},$zoom';
    if (_cache.containsKey(key)) return _cache[key];
    try {
      final r = await http.get(
        Uri.parse('https://nominatim.openstreetmap.org/reverse'
            '?format=jsonv2&lat=$lat&lon=$lon&zoom=$zoom&accept-language=de'),
        headers: {'User-Agent': 'Unterwegs-App (howeverto.me)'},
      ).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final a = (j['address'] as Map<String, dynamic>?) ?? {};
      final n = (j['name'] as String?)?.trim();
      final v = (n != null && n.isNotEmpty)
          ? n
          : (a['peak'] ?? a['hamlet'] ?? a['village'] ?? a['town'] ?? a['city'] ?? a['municipality']) as String?;
      _cache[key] = v;
      return v;
    } catch (_) {
      return null;
    }
  }

  /// Ort im Sinne von Gemeinde/Dorf
  static Future<String?> village(double lat, double lon) async {
    try {
      final r = await http.get(
        Uri.parse('https://nominatim.openstreetmap.org/reverse'
            '?format=jsonv2&lat=$lat&lon=$lon&zoom=12&accept-language=de'),
        headers: {'User-Agent': 'Unterwegs-App (howeverto.me)'},
      ).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      final a = ((jsonDecode(r.body) as Map<String, dynamic>)['address'] as Map<String, dynamic>?) ?? {};
      return (a['village'] ?? a['town'] ?? a['city'] ?? a['municipality']) as String?;
    } catch (_) {
      return null;
    }
  }
}

class GeneratedTexts {
  final String website;
  final String instagram;
  final List<String> hashtags;
  GeneratedTexts(this.website, this.instagram, this.hashtags);
}

/// Erstellt Textvorschläge aus den Tourdaten:
/// ausführlich für die Webseite, kurz für Instagram (max. 5 Hashtags).
class TextGenerator {
  static final _rnd = math.Random();
  static T _pick<T>(List<T> l) => l[_rnd.nextInt(l.length)];

  static String _tag(String s) {
    const map = {'ä': 'ae', 'ö': 'oe', 'ü': 'ue', 'Ä': 'Ae', 'Ö': 'Oe', 'Ü': 'Ue', 'ß': 'ss', 'é': 'e', 'è': 'e', 'à': 'a'};
    var t = s;
    map.forEach((k, v) => t = t.replaceAll(k, v));
    t = t.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    return t.isEmpty ? '' : '#${t.toLowerCase()}';
  }

  static Future<GeneratedTexts> forTour(Tour t, {int? steps}) async {
    final st = t.stats;
    final pts = t.points;
    String? start, top, end;
    if (pts.isNotEmpty) {
      final hi = pts.reduce((a, b) => a.ele >= b.ele ? a : b);
      final results = await Future.wait([
        Places.village(pts.first.lat, pts.first.lon),
        Places.name(hi.lat, hi.lon, zoom: 16),
        Places.village(pts.last.lat, pts.last.lon),
      ]);
      start = results[0];
      top = results[1];
      end = results[2];
    }
    final roundTrip = pts.length > 1 &&
        haversine(pts.first.lat, pts.first.lon, pts.last.lat, pts.last.lon) < 500;
    final km = fmtDistance(st.distance);
    final up = st.ascent.round();
    final down = st.descent.round();
    final hours = fmtHours(st.moving.inMinutes > 0 ? st.moving : st.duration);
    final maxEle = st.maxEle?.round();
    final season = _season(t.created.month);
    final diffText = {
      'T1': 'eine gemütliche Wanderung auf gut ausgebauten Wegen (T1)',
      'T2': 'eine klassische Bergwanderung (T2) – gutes Schuhwerk reicht',
      'T3': 'eine anspruchsvolle Bergwanderung (T3) – Trittsicherheit ist gefragt',
      'T4': 'eine Alpinwanderung (T4) – stellenweise braucht es die Hände',
      'T5': 'eine anspruchsvolle Alpinwanderung (T5) – nur für Geübte',
      'T6': 'eine schwierige Alpinwanderung (T6) – nur für sehr Erfahrene',
    }[t.difficulty];

    // ---------- Webseite ----------
    final b = StringBuffer();
    final intro = top != null
        ? _pick([
            'Es ging hoch hinaus – Ziel war $top.',
            'Diesmal stand $top auf dem Programm.',
            'Ein ${season.adj} Tag in den Bergen – mit $top als Ziel.',
          ])
        : _pick([
            'Wieder einmal unterwegs – ein ${season.adj} Tag draussen.',
            'Raus aus dem Alltag, rein in die Natur.',
          ]);
    b.writeln(intro);
    b.writeln();

    final route = StringBuffer();
    if (start != null) {
      route.write('Los ging es in $start');
      if (roundTrip) {
        route.write(', und am Ende war ich wieder am Ausgangspunkt zurück');
      } else if (end != null && end != start) {
        route.write(', das Ziel war $end');
      }
      route.write('. ');
    }
    if (t.hasTrack) {
      route.write('Insgesamt waren es $km mit $up Höhenmetern im Aufstieg'
          '${down > 0 ? ' und $down im Abstieg' : ''}. ');
    } else if (st.distance > 0) {
      route.write('Insgesamt waren es $km. ');
    }
    route.write('Reine Gehzeit: rund $hours.');
    if (maxEle != null) route.write(' Der höchste Punkt lag auf $maxEle m ü. M.');
    b.writeln(route.toString().trim());
    b.writeln();

    if (diffText != null) {
      b.writeln('Von der Schwierigkeit her ist das $diffText.');
      b.writeln();
    }
    final captions = t.photos.map((p) => p.caption.trim()).where((c) => c.isNotEmpty).toList();
    if (captions.isNotEmpty) {
      b.writeln('Unterwegs: ${captions.join(' · ')}.');
      b.writeln();
    }
    if (steps != null && steps > 0) {
      b.writeln('Der Schrittzähler meldete am Ende $steps Schritte.');
      b.writeln();
    }
    b.writeln(_pick([
      'Fazit: Eine Tour, die ich gerne wieder mache. Die Route zum Nachwandern gibt es unten als GPX-Datei.',
      'Mein Tipp: früh starten, genug Wasser einpacken und oben die Aussicht geniessen. Die GPX-Datei zum Nachwandern findest du unten.',
      'Wer die Tour nachwandern möchte: Karte, Höhenprofil und GPX-Datei sind unten im Beitrag.',
    ]));
    if (t.text.trim().isNotEmpty) {
      b.writeln();
      b.writeln('---');
      b.writeln(t.text.trim());
    }

    // ---------- Instagram ----------
    final place = top ?? start;
    final first = place != null
        ? _pick(['$place ⛰️', 'Unterwegs: $place 🥾', '$place – was für ein Tag ☀️'])
        : _pick(['Wieder unterwegs 🥾', 'Bergtag ⛰️']);
    final insta = StringBuffer()
      ..writeln(first)
      ..writeln(t.hasTrack ? '$km · ↑ $up m · $hours' : [if (st.distance > 0) km, hours].join(' · '))
      ..writeln()
      ..writeln('Ganze Tour mit Karte auf howeverto.me 🔗');

    final tags = <String>[];
    void add(String s) {
      final x = _tag(s);
      if (x.length > 2 && !tags.contains(x) && tags.length < 5) tags.add(x);
    }

    if (top != null) add(top);
    add(up > 600 ? 'Bergwandern' : 'Wandern');
    add('Schweiz');
    if (start != null && start != top) add(start);
    add(season.tag);
    add('Unterwegs');

    return GeneratedTexts(b.toString().trim(), '${insta.toString().trim()}\n\n${tags.join(' ')}', tags);
  }

  static ({String adj, String tag}) _season(int m) {
    if (m >= 3 && m <= 5) return (adj: 'frühlingshafter', tag: 'Frühling');
    if (m >= 6 && m <= 8) return (adj: 'sommerlicher', tag: 'Sommer');
    if (m >= 9 && m <= 11) return (adj: 'herbstlicher', tag: 'Herbst');
    return (adj: 'winterlicher', tag: 'Winter');
  }
}
