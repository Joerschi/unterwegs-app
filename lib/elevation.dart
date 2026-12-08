import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import 'models.dart';

/// GPS-Höhen sind ungenau (und auf Android ellipsoidisch, ~50 m zu hoch).
/// In der Schweiz ersetzen wir sie durch Höhen aus dem swisstopo-Höhenmodell.
class ElevationService {
  static bool inSwitzerland(double lat, double lon) =>
      lat > 45.75 && lat < 47.9 && lon > 5.9 && lon < 10.6;

  /// WGS84 → LV95 (Näherungsformeln von swisstopo, ca. 1 m genau)
  static List<double> toLv95(double lat, double lon) {
    final phi = (lat * 3600 - 169028.66) / 10000;
    final lam = (lon * 3600 - 26782.5) / 10000;
    final e = 2600072.37 +
        211455.93 * lam -
        10938.51 * lam * phi -
        0.36 * lam * phi * phi -
        44.54 * lam * lam * lam;
    final n = 1200147.07 +
        308807.95 * phi +
        3745.25 * lam * lam +
        76.63 * phi * phi -
        194.56 * lam * lam * phi +
        119.79 * phi * phi * phi;
    return [e, n];
  }

  /// Gibt true zurück, wenn die Höhen korrigiert wurden.
  static Future<bool> correct(Tour tour) async {
    final pts = tour.points;
    if (pts.length < 2) return false;
    final inCh = pts.where((p) => inSwitzerland(p.lat, p.lon)).length;
    if (inCh < pts.length * 0.9) return false;

    // kumulierte Distanz entlang der Route (in LV95-Metern)
    final lv = pts.map((p) => toLv95(p.lat, p.lon)).toList();
    final cum = <double>[0];
    for (var i = 1; i < lv.length; i++) {
      final dx = lv[i][0] - lv[i - 1][0], dy = lv[i][1] - lv[i - 1][1];
      cum.add(cum.last + math.sqrt(dx * dx + dy * dy));
    }
    if (cum.last < 20) return false;

    // höchstens ~900 Stützpunkte an swisstopo schicken
    final step = math.max(1, (lv.length / 900).ceil());
    final coords = <List<double>>[];
    for (var i = 0; i < lv.length; i += step) {
      coords.add([_r(lv[i][0]), _r(lv[i][1])]);
    }
    if (coords.last[0] != _r(lv.last[0])) {
      coords.add([_r(lv.last[0]), _r(lv.last[1])]);
    }
    final nb = math.min(1000, math.max(coords.length, 200));

    final res = await http
        .post(
          Uri.parse('https://api3.geo.admin.ch/rest/services/profile.json'),
          body: {
            'geom': jsonEncode({'type': 'LineString', 'coordinates': coords}),
            'sr': '2056',
            'nb_points': '$nb',
            'distinct_points': 'true',
          },
        )
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) return false;
    final data = jsonDecode(res.body) as List<dynamic>;
    final prof = <List<double>>[]; // [dist, alt]
    for (final d in data) {
      final m = d as Map<String, dynamic>;
      final alts = m['alts'] as Map<String, dynamic>?;
      final alt = (alts?['COMB'] ?? alts?['DTM2'] ?? alts?['DTM25']) as num?;
      final dist = m['dist'] as num?;
      if (alt != null && dist != null) {
        prof.add([dist.toDouble(), alt.toDouble()]);
      }
    }
    if (prof.length < 2) return false;

    // Profil-Distanz auf unsere Distanz skalieren (Stützpunkte sind vereinfacht)
    final scale = prof.last[0] > 0 ? cum.last / prof.last[0] : 1.0;
    var j = 0;
    for (var i = 0; i < pts.length; i++) {
      final x = cum[i] / scale;
      while (j < prof.length - 2 && prof[j + 1][0] < x) {
        j++;
      }
      final a = prof[j], b = prof[j + 1];
      final span = b[0] - a[0];
      final f = span <= 0 ? 0.0 : ((x - a[0]) / span).clamp(0.0, 1.0).toDouble();
      pts[i].ele = a[1] + (b[1] - a[1]) * f;
    }
    tour.elevationCorrected = true;
    tour.invalidateStats();
    return true;
  }

  static double _r(double v) => (v * 10).round() / 10;
}
