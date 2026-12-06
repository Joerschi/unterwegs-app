import 'models.dart';

/// Liest Trackpunkte aus einer GPX-Datei (z. B. aus Samsung Health, Komoot, Strava).
class Gpx {
  static final _pt = RegExp(r'<(?:\w+:)?(trkpt|rtept)\b([^>]*?)(/>|>([\s\S]*?)</(?:\w+:)?\1>)');
  static final _lat = RegExp(r'''lat\s*=\s*["']([-0-9.eE+]+)["']''');
  static final _lon = RegExp(r'''lon\s*=\s*["']([-0-9.eE+]+)["']''');
  static final _ele = RegExp(r'<(?:\w+:)?ele>\s*([-0-9.eE+]+)\s*<');
  static final _time = RegExp(r'<(?:\w+:)?time>\s*([^<]+?)\s*<');
  static final _seg = RegExp(r'<(?:\w+:)?trkseg\b');
  static final _name = RegExp(r'<(?:\w+:)?name>\s*(?:<!\[CDATA\[)?([^<\]]+)');

  static final _cad = RegExp(r'<(?:\w+:)?cad>\s*(\d+)');

  /// Schritte aus der Kadenz (Schritte pro Minute), z. B. in GPX von Samsung Health.
  /// Gibt null zurück, wenn die Datei keine Kadenz enthält.
  static int? steps(String xml) {
    double total = 0;
    var found = false;
    DateTime? last;
    int? lastCad;
    for (final m in _pt.allMatches(xml)) {
      final body = m.group(4) ?? '';
      final t = DateTime.tryParse(_time.firstMatch(body)?.group(1) ?? '');
      final c = int.tryParse(_cad.firstMatch(body)?.group(1) ?? '');
      if (t != null && last != null && lastCad != null) {
        final dt = t.difference(last).inMilliseconds / 1000;
        if (dt > 0 && dt < 30) total += lastCad * dt / 60;
      }
      if (c != null) found = true;
      last = t ?? last;
      lastCad = c ?? lastCad;
    }
    return found && total > 0 ? total.round() : null;
  }

  static String? name(String xml) => _name.firstMatch(xml)?.group(1)?.trim();

  static List<TrackPoint> parse(String xml) {
    final out = <TrackPoint>[];
    // Positionen der Segmentanfänge, damit Pausen als Lücken erhalten bleiben
    final segStarts = _seg.allMatches(xml).map((m) => m.start).toList();
    var segIdx = 0;
    DateTime? lastTime;
    for (final m in _pt.allMatches(xml)) {
      final attrs = m.group(2) ?? '';
      final lat = double.tryParse(_lat.firstMatch(attrs)?.group(1) ?? '');
      final lon = double.tryParse(_lon.firstMatch(attrs)?.group(1) ?? '');
      if (lat == null || lon == null) continue;
      final body = m.group(4) ?? '';
      final ele = double.tryParse(_ele.firstMatch(body)?.group(1) ?? '') ?? 0;
      var time = DateTime.tryParse(_time.firstMatch(body)?.group(1) ?? '')?.toLocal();
      time ??= lastTime?.add(const Duration(seconds: 1)) ?? DateTime.now();
      lastTime = time;
      var newSeg = false;
      while (segIdx < segStarts.length && segStarts[segIdx] < m.start) {
        newSeg = out.isNotEmpty;
        segIdx++;
      }
      out.add(TrackPoint(lat: lat, lon: lon, ele: ele, time: time, newSegment: newSeg));
    }
    return out;
  }
}
