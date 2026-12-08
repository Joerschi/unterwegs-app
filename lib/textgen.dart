import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import 'format.dart';
import 'models.dart';

/// Ortsnamen zu Koordinaten (OpenStreetMap / Nominatim).
class Places {
  static final Map<String, String?> _cache = {};

  // Nominatim erlaubt nur 1 Anfrage pro Sekunde – sonst kommen keine Ortsnamen zurück
  // (und die Texte werden allgemein). Anfragen werden deshalb nacheinander gestellt.
  static Future<void> _gate = Future.value();
  static Future<http.Response> _get(Uri u) {
    final run = _gate.then((_) => http
        .get(u, headers: {'User-Agent': 'Unterwegs-App (howeverto.me)'}).timeout(const Duration(seconds: 10)));
    _gate = run.then((_) {}, onError: (_) {}).then((_) => Future.delayed(const Duration(milliseconds: 1100)));
    return run;
  }

  static Future<String?> name(double lat, double lon, {int zoom = 14}) async {
    final key = '${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)},$zoom';
    if (_cache.containsKey(key)) return _cache[key];
    try {
      final r = await _get(Uri.parse('https://nominatim.openstreetmap.org/reverse'
          '?format=jsonv2&lat=$lat&lon=$lon&zoom=$zoom&accept-language=de'));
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
    final key = 'v${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)}';
    if (_cache.containsKey(key)) return _cache[key];
    try {
      final r = await _get(Uri.parse('https://nominatim.openstreetmap.org/reverse'
          '?format=jsonv2&lat=$lat&lon=$lon&zoom=12&accept-language=de'));
      if (r.statusCode != 200) return null;
      final a = ((jsonDecode(r.body) as Map<String, dynamic>)['address'] as Map<String, dynamic>?) ?? {};
      final v = (a['village'] ?? a['town'] ?? a['city'] ?? a['municipality']) as String?;
      _cache[key] = v;
      return v;
    } catch (_) {
      return null;
    }
  }
}

class GeneratedTexts {
  final String website;
  final String instagram;
  final List<String> hashtags;
  /// Tags für den Webseiten-Beitrag (Orte, Art, Region)
  final List<String> webTags;
  GeneratedTexts(this.website, this.instagram, this.hashtags, [this.webTags = const []]);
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
    // Aufbau wie in den eigenen Beiträgen: Einstieg, Zwischenüberschriften, Fazit.
    final b = StringBuffer();
    void para(String x) {
      b.writeln(x.trim());
      b.writeln();
    }

    // Überschrift direkt über dem Absatz (ohne Leerzeile dazwischen)
    void head(String x) => b.writeln('## ${x.trim()}');

    final moto = t.mapType == 'moto';
    final startTime = st.start ?? t.created;
    final hour = startTime.hour;
    final dayPart = hour < 10
        ? 'am frühen Morgen'
        : hour < 12
            ? 'am Vormittag'
            : hour < 14
                ? 'über Mittag'
                : hour < 17
                    ? 'am Nachmittag'
                    : 'gegen Abend';
    final km1 = st.distance / 1000;
    final lengthWord = km1 < 5
        ? 'eine kurze Runde'
        : km1 < 10
            ? 'eine gemütliche Runde'
            : km1 < 18
                ? 'eine schöne, ausgiebige Tour'
                : 'eine richtig lange Tour';
    final captions = t.photos.map((p) => p.caption.trim()).where((c) => c.isNotEmpty).toList();
    final goal = top ?? end ?? start;
    final hasUp = t.hasTrack && up > 30;

    // Einstieg
    if (goal != null) {
      para(_pick([
        '${season.adj[0].toUpperCase()}${season.adj.substring(1)} Tag, Zeit für frische Luft: Diesmal ging es für mich ${moto ? 'mit dem Töff' : 'zu Fuss'} nach **$goal**. ${_pick(['Kein grosser Plan, einfach los – und genau das hat sich gelohnt.', 'Manchmal braucht es nicht viel, um den Kopf frei zu bekommen.', 'Eine Tour, die zeigt, wie schön es direkt vor der Haustür ist.'])}',
        'Raus aus dem Alltag, rein in die Natur: $dayPart bin ich ${moto ? 'mit dem Töff' : 'mit den Wanderschuhen'} Richtung **$goal** aufgebrochen. ${_pick(['Und eins kann ich vorweg sagen: Es war ein richtig guter Tag.', 'Genau so stelle ich mir einen perfekten Ausflug vor.'])}',
      ]));
    } else {
      para('Raus aus dem Alltag, rein in die Natur: $dayPart war ich wieder einmal ${moto ? 'mit dem Töff' : 'zu Fuss'} unterwegs – $lengthWord an einem ${season.adj.replaceAll(RegExp(r'er$'), 'en')} Tag.');
    }

    // Start
    head(_pick(['Der Start', 'Los geht\'s', 'Die ersten Kilometer']));
    final startPara = StringBuffer();
    if (start != null) {
      startPara.write('Gestartet bin ich in **$start**, ${_pick(['kurz nach', 'gegen', 'um'])} ${hour} Uhr. ');
    } else {
      startPara.write('Los ging es ${_pick(['kurz nach', 'gegen'])} $hour Uhr. ');
    }
    startPara.write(_pick([
      'Die ersten Schritte sind immer die schönsten: noch frisch, voller Vorfreude und mit dem Blick schon auf dem, was kommt.',
      'Am Anfang lässt man es locker angehen, findet seinen Rhythmus und merkt, wie der Alltag langsam zurückbleibt.',
      'Schon nach kurzer Zeit war klar: Das wird ein guter Tag draussen.',
    ]));
    if (season.tag == 'Winter') {
      startPara.write(' ${_pick(['Der Schnee knirschte unter den Schuhen, die Luft war kalt und klar.', 'Alles war weiss verschneit – Winterstimmung pur.'])}');
    } else if (season.tag == 'Herbst') {
      startPara.write(' Die Farben des Herbstes machten den Weg gleich doppelt schön.');
    } else if (season.tag == 'Sommer') {
      startPara.write(' Die Sonne meinte es gut, und überall war es grün.');
    } else {
      startPara.write(' Überall erwachte die Natur, alles wirkte frisch und neu.');
    }
    para(startPara.toString());

    // Unterwegs
    head(_pick(['Unterwegs', 'Auf dem Weg', 'Schritt für Schritt']));
    final way = StringBuffer();
    way.write('Insgesamt waren es **$km**');
    if (hasUp) {
      way.write(' mit **$up Höhenmetern** im Aufstieg${down > 0 ? ' und $down im Abstieg' : ''}');
    }
    way.write('. ');
    if (hasUp) {
      way.write(up > 800
          ? 'Das geht in die Beine – aber genau dafür ist man ja unterwegs. '
          : up > 300
              ? 'Ein paar Steigungen sind dabei, nichts Wildes, aber genug, um warm zu werden. '
              : 'Es geht meist gemütlich dahin, ideal zum Geniessen. ');
    }
    if (roundTrip) {
      way.write(_pick([
        'Als Rundtour angelegt, war ich am Ende wieder genau dort, wo alles angefangen hat. ',
        'Eine schöne Runde – Start und Ziel am gleichen Ort, kein Umweg zurück. ',
      ]));
    } else if (end != null && end != start) {
      way.write('Das Ziel der Strecke war **$end**. ');
    }
    way.write('Reine ${moto ? 'Fahrzeit' : 'Gehzeit'}: rund **$hours**. ');
    if (diffText != null) way.write('Von der Schwierigkeit her ist das $diffText.');
    para(way.toString());
    if (captions.isNotEmpty) {
      final c = captions.take(4).toList();
      para(_pick([
        'Ein paar Momente, die mir besonders geblieben sind: ${c.join(', ')}. Genau dafür lohnt es sich, immer wieder stehen zu bleiben und die Kamera zu zücken.',
        'Unterwegs gab es viel zu sehen – ${c.join(', ')}. Die Fotos unten zeigen es besser, als Worte es könnten.',
      ]));
    } else if (t.photos.isNotEmpty) {
      para('Immer wieder bin ich stehen geblieben, um ein Foto zu machen – ${t.photos.length} Momente habe ich mitgebracht, du findest sie unten in der Galerie.');
    }

    // Ziel
    if (top != null || maxEle != null) {
      head(top != null ? 'Oben ${top.toLowerCase().startsWith('alp') || top.toLowerCase().startsWith('klewen') ? 'auf der' : 'beim'} $top' : 'Am höchsten Punkt');
      para('${maxEle != null ? 'Auf $maxEle m ü. M. ' : ''}${_pick([
        'war es Zeit für eine Pause. Einfach dasitzen, durchatmen und die Aussicht geniessen – das sind die Momente, für die ich unterwegs bin.',
        'wurde ich mit einer Aussicht belohnt, die jeden Schritt wert war. Kurz innehalten, ein paar Fotos – und das Panorama auf mich wirken lassen.',
      ])}');
    }

    // Fazit
    head('Fazit');
    final fazit = StringBuffer();
    fazit.write(_pick([
      '$lengthWord, die ich jederzeit wieder machen würde. ',
      'Ein rundum gelungener Tag draussen – genau so darf es sein. ',
    ]));
    if (steps != null && steps > km1 * 700) {
      fazit.write('Am Ende zeigte der Schrittzähler **$steps Schritte** – verdient! ');
    }
    fazit.write(_pick([
      'Mein Tipp: früh genug starten, genug zu trinken einpacken und sich Zeit für die Aussicht nehmen.',
      'Wer die Tour nachmachen möchte: Die Route siehst du unten auf der Karte.',
      'Ich freue mich schon auf die nächste Tour – bis bald, unterwegs!',
    ]));
    para(fazit.toString());

    if (t.text.trim().isNotEmpty && !t.text.contains('## ')) {
      head('Meine Notizen');
      para(t.text.trim());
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

    // Tags für die Webseite – im Stil der eigenen Beiträge (Ort, Gipfel, Art, Schweiz)
    final web = <String>[];
    void w(String? x) {
      final v = x?.trim();
      if (v == null || v.isEmpty) return;
      if (web.any((e) => e.toLowerCase() == v.toLowerCase())) return;
      web.add(v);
    }

    w(top);
    if (start != top) w(start);
    if (end != start && end != top) w(end);
    w(moto ? 'Motorrad' : t.mapType == 'trip' ? 'Urlaub' : 'Wandern');
    if (!moto && (maxEle ?? 0) > 1500) w('Berge');
    if (_inCh(t)) w('Schweiz');

    return GeneratedTexts(
        b.toString().trim(), '${insta.toString().trim()}\n\n${tags.join(' ')}', tags, web.take(8).toList());
  }

  static bool _inCh(Tour t) {
    if (t.points.isEmpty) return true;
    final p = t.points[t.points.length ~/ 2];
    return p.lat > 45.8 && p.lat < 47.85 && p.lon > 5.9 && p.lon < 10.55;
  }

  static ({String adj, String tag}) _season(int m) {
    if (m >= 3 && m <= 5) return (adj: 'frühlingshafter', tag: 'Frühling');
    if (m >= 6 && m <= 8) return (adj: 'sommerlicher', tag: 'Sommer');
    if (m >= 9 && m <= 11) return (adj: 'herbstlicher', tag: 'Herbst');
    return (adj: 'winterlicher', tag: 'Winter');
  }
}
