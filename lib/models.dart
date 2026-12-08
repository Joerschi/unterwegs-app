import 'dart:math' as math;

/// Ein GPS-Punkt der Route.
class TrackPoint {
  final double lat;
  final double lon;
  double ele;
  final DateTime time;
  final double acc;

  /// true, wenn hier nach einer Pause ein neues Teilstück beginnt.
  final bool newSegment;

  TrackPoint({
    required this.lat,
    required this.lon,
    required this.ele,
    required this.time,
    this.acc = 0,
    this.newSegment = false,
  });

  List<dynamic> toJson() => [
        _r(lat, 6),
        _r(lon, 6),
        _r(ele, 1),
        time.millisecondsSinceEpoch,
        _r(acc, 1),
        newSegment ? 1 : 0,
      ];

  factory TrackPoint.fromJson(List<dynamic> j) => TrackPoint(
        lat: (j[0] as num).toDouble(),
        lon: (j[1] as num).toDouble(),
        ele: (j[2] as num).toDouble(),
        time: DateTime.fromMillisecondsSinceEpoch(j[3] as int),
        acc: j.length > 4 ? (j[4] as num).toDouble() : 0,
        newSegment: j.length > 5 && j[5] == 1,
      );
}

double _r(double v, int digits) {
  final f = math.pow(10, digits);
  return (v * f).round() / f;
}

class TourPhoto {
  String path;
  double? lat;
  double? lon;
  DateTime time;
  String caption;
  int? wpId;
  String? wpUrl;

  TourPhoto({
    required this.path,
    this.lat,
    this.lon,
    required this.time,
    this.caption = '',
    this.wpId,
    this.wpUrl,
  });

  Map<String, dynamic> toJson() => {
        'path': path,
        'lat': lat,
        'lon': lon,
        'time': time.millisecondsSinceEpoch,
        'caption': caption,
        'wpId': wpId,
        'wpUrl': wpUrl,
      };

  factory TourPhoto.fromJson(Map<String, dynamic> j) => TourPhoto(
        path: j['path'] as String,
        lat: (j['lat'] as num?)?.toDouble(),
        lon: (j['lon'] as num?)?.toDouble(),
        time: DateTime.fromMillisecondsSinceEpoch(j['time'] as int),
        caption: (j['caption'] as String?) ?? '',
        wpId: j['wpId'] as int?,
        wpUrl: j['wpUrl'] as String?,
      );
}

/// SAC-Wanderskala
const difficulties = <String, String>{
  '': 'keine Angabe',
  'T1': 'T1 – Wandern',
  'T2': 'T2 – Bergwandern',
  'T3': 'T3 – anspruchsvolles Bergwandern',
  'T4': 'T4 – Alpinwandern',
  'T5': 'T5 – anspruchsvolles Alpinwandern',
  'T6': 'T6 – schwieriges Alpinwandern',
};

class Tour {
  final String id;
  String title;
  String text;
  String difficulty;
  String instagram;

  /// Art für die Karte auf der Startseite: hike | moto | trip
  String mapType;

  /// Untertitel (orange Zeile unter der Überschrift) und Highlight für die Info-Leiste
  String subtitle;
  String highlight;

  /// Schlagwörter für den Beitrag (Tags auf der Webseite), z. B. Klewenalp, Wandern, Schweiz
  List<String> tags;
  final DateTime created;
  final List<TrackPoint> points;
  final List<TourPhoto> photos;
  bool finished;
  bool elevationCorrected;

  /// Aus Samsung Health / Health Connect übernommen (ohne GPS-Strecke)
  String activity;
  String source;
  String? importId;
  DateTime? importStart;
  DateTime? importEnd;
  double? importDistance; // m
  int? importCalories;
  int? importSteps;
  int? wpPostId;
  String? wpLink;

  /// 'publish' | 'draft' | '' – Stand auf der Webseite
  String wpStatus;

  /// true = mit einem eigenen (von Hand gestalteten) Beitrag verknüpft:
  /// es wird nur die Strecke ergänzt, der Inhalt bleibt unangetastet.
  bool wpExisting;

  /// Vorschlag aus dem Abgleich (noch nicht bestätigt)
  int? wpSuggestId;
  String? wpSuggestTitle;

  /// Letzte Änderung des Beitrags auf der Webseite (modified_gmt) beim letzten Abgleich
  String? wpModified;

  /// Text nach dem ersten Hochladen nur noch in WordPress bearbeiten
  bool textOnlyInWp;

  Tour({
    required this.id,
    this.title = '',
    this.text = '',
    this.difficulty = '',
    this.instagram = '',
    this.mapType = 'hike',
    this.subtitle = '',
    this.highlight = '',
    List<String>? tags,
    required this.created,
    List<TrackPoint>? points,
    List<TourPhoto>? photos,
    this.finished = false,
    this.elevationCorrected = false,
    this.activity = '',
    this.source = '',
    this.importId,
    this.importStart,
    this.importEnd,
    this.importDistance,
    this.importCalories,
    this.importSteps,
    this.wpPostId,
    this.wpLink,
    this.wpStatus = '',
    this.wpExisting = false,
    this.wpSuggestId,
    this.wpSuggestTitle,
    this.wpModified,
    this.textOnlyInWp = false,
  })  : points = points ?? [],
        tags = tags ?? [],
        photos = photos ?? [];

  factory Tour.create() {
    final now = DateTime.now();
    return Tour(id: now.millisecondsSinceEpoch.toString(), created: now);
  }

  String get displayTitle {
    if (title.trim().isNotEmpty) return title.trim();
    final d = created;
    return 'Tour vom ${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'text': text,
        'difficulty': difficulty,
        'instagram': instagram,
        'mapType': mapType,
        'subtitle': subtitle,
        'highlight': highlight,
        'tags': tags,
        'created': created.millisecondsSinceEpoch,
        'points': points.map((p) => p.toJson()).toList(),
        'photos': photos.map((p) => p.toJson()).toList(),
        'finished': finished,
        'elevationCorrected': elevationCorrected,
        'activity': activity,
        'source': source,
        'importId': importId,
        'importStart': importStart?.millisecondsSinceEpoch,
        'importEnd': importEnd?.millisecondsSinceEpoch,
        'importDistance': importDistance,
        'importCalories': importCalories,
        'importSteps': importSteps,
        'wpPostId': wpPostId,
        'wpLink': wpLink,
        'wpStatus': wpStatus,
        'wpExisting': wpExisting,
        'wpSuggestId': wpSuggestId,
        'wpSuggestTitle': wpSuggestTitle,
        'wpModified': wpModified,
        'textOnlyInWp': textOnlyInWp,
      };

  factory Tour.fromJson(Map<String, dynamic> j) => Tour(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? '',
        text: (j['text'] as String?) ?? '',
        difficulty: (j['difficulty'] as String?) ?? '',
        instagram: (j['instagram'] as String?) ?? '',
        mapType: (j['mapType'] as String?) ?? 'hike',
        subtitle: (j['subtitle'] as String?) ?? '',
        highlight: (j['highlight'] as String?) ?? '',
        tags: ((j['tags'] as List?) ?? []).map((e) => e.toString()).toList(),
        created: DateTime.fromMillisecondsSinceEpoch(j['created'] as int),
        points: ((j['points'] as List?) ?? [])
            .map((p) => TrackPoint.fromJson(p as List<dynamic>))
            .toList(),
        photos: ((j['photos'] as List?) ?? [])
            .map((p) => TourPhoto.fromJson(p as Map<String, dynamic>))
            .toList(),
        finished: (j['finished'] as bool?) ?? false,
        elevationCorrected: (j['elevationCorrected'] as bool?) ?? false,
        activity: (j['activity'] as String?) ?? '',
        source: (j['source'] as String?) ?? '',
        importId: j['importId'] as String?,
        importStart: j['importStart'] == null ? null : DateTime.fromMillisecondsSinceEpoch(j['importStart'] as int),
        importEnd: j['importEnd'] == null ? null : DateTime.fromMillisecondsSinceEpoch(j['importEnd'] as int),
        importDistance: (j['importDistance'] as num?)?.toDouble(),
        importCalories: j['importCalories'] as int?,
        importSteps: j['importSteps'] as int?,
        wpPostId: j['wpPostId'] as int?,
        wpLink: j['wpLink'] as String?,
        wpStatus: (j['wpStatus'] as String?) ?? (j['wpPostId'] != null ? 'draft' : ''),
        wpExisting: (j['wpExisting'] as bool?) ?? false,
        wpSuggestId: j['wpSuggestId'] as int?,
        wpSuggestTitle: j['wpSuggestTitle'] as String?,
        wpModified: j['wpModified'] as String?,
        textOnlyInWp: (j['textOnlyInWp'] as bool?) ?? false,
      );

  bool get hasTrack => points.length >= 2;

  bool get isShared => wpPostId != null;

  /// Art automatisch aus der Geschwindigkeit: schnell = Motorrad
  static String guessType(List<TrackPoint> pts) {
    final st = TourStats.compute(pts);
    final h = st.moving.inSeconds / 3600;
    if (h <= 0) return 'hike';
    final kmh = st.distance / 1000 / h;
    return kmh > 14 ? 'moto' : 'hike';
  }

  // Statistik zwischenspeichern – die Berechnung über tausende Punkte ist teuer und
  // wird beim Sortieren/Anzeigen sehr oft abgefragt.
  TourStats? _statsCache;
  int? _statsKey;
  int _statsVersion = 0;

  /// nach Änderungen an Punkten (z. B. Höhenkorrektur) aufrufen
  void invalidateStats() => _statsVersion++;

  TourStats get stats {
    final key = Object.hash(
      points.length,
      points.isEmpty ? null : points.first.time,
      points.isEmpty ? null : points.last.time,
      importStart,
      importEnd,
      importDistance,
      elevationCorrected,
      _statsVersion,
    );
    if (_statsCache != null && _statsKey == key) return _statsCache!;
    _statsKey = key;
    return _statsCache = _computeStats();
  }

  TourStats _computeStats() {
    if (hasTrack || importStart == null || importEnd == null) {
      return TourStats.compute(points);
    }
    final d = importEnd!.difference(importStart!);
    return TourStats(
      distance: importDistance ?? 0,
      duration: d,
      moving: d,
      start: importStart,
      end: importEnd,
    );
  }
}

/// Entfernung zwischen zwei Koordinaten in Metern.
double haversine(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  final dLat = _rad(lat2 - lat1);
  final dLon = _rad(lon2 - lon1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_rad(lat1)) *
          math.cos(_rad(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return 2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _rad(double d) => d * math.pi / 180;

class TourStats {
  final double distance; // m
  final double ascent; // m
  final double descent; // m
  final Duration duration;
  final Duration moving;
  final double? minEle;
  final double? maxEle;
  final DateTime? start;
  final DateTime? end;

  const TourStats({
    this.distance = 0,
    this.ascent = 0,
    this.descent = 0,
    this.duration = Duration.zero,
    this.moving = Duration.zero,
    this.minEle,
    this.maxEle,
    this.start,
    this.end,
  });

  /// Höhenschwelle gegen GPS-Rauschen
  static const _threshold = 4.0;

  static TourStats compute(List<TrackPoint> pts) {
    if (pts.isEmpty) return const TourStats();
    double dist = 0, up = 0, down = 0;
    int movingMs = 0;
    double minE = pts.first.ele, maxE = pts.first.ele;
    double ref = pts.first.ele;
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      if (b.ele < minE) minE = b.ele;
      if (b.ele > maxE) maxE = b.ele;
      if (b.newSegment) {
        ref = b.ele;
        continue;
      }
      final d = haversine(a.lat, a.lon, b.lat, b.lon);
      dist += d;
      final dt = b.time.difference(a.time).inMilliseconds;
      if (dt > 0 && dt < 5 * 60 * 1000 && d / (dt / 1000) > 0.3) {
        movingMs += dt;
      }
      final diff = b.ele - ref;
      if (diff > _threshold) {
        up += diff;
        ref = b.ele;
      } else if (diff < -_threshold) {
        down -= diff;
        ref = b.ele;
      }
    }
    return TourStats(
      distance: dist,
      ascent: up,
      descent: down,
      duration: pts.last.time.difference(pts.first.time),
      moving: Duration(milliseconds: movingMs),
      minEle: minE,
      maxEle: maxE,
      start: pts.first.time,
      end: pts.last.time,
    );
  }

  Map<String, dynamic> toJson() => {
        'distance_m': distance.round(),
        'ascent_m': ascent.round(),
        'descent_m': descent.round(),
        'duration_s': duration.inSeconds,
        'moving_s': moving.inSeconds,
        'min_ele': minEle?.round(),
        'max_ele': maxEle?.round(),
        'start': start?.toIso8601String(),
        'end': end?.toIso8601String(),
      };
}
