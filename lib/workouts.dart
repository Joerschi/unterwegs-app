import 'package:flutter/services.dart';
import 'package:health/health.dart';

import 'models.dart';

class Workout {
  final String id;
  final DateTime start;
  final DateTime end;
  final String type; // z. B. HIKING
  final String source;
  final double? distance; // m
  final int? calories;
  final int? steps;

  Workout({
    required this.id,
    required this.start,
    required this.end,
    required this.type,
    required this.source,
    this.distance,
    this.calories,
    this.steps,
  });

  String get label => activityLabel(type);
}

const _labels = {
  'HIKING': '🥾 Wandern',
  'WALKING': '🚶 Gehen',
  'RUNNING': '🏃 Laufen',
  'RUNNING_TREADMILL': '🏃 Laufband',
  'BIKING': '🚴 Velo',
  'BIKING_STATIONARY': '🚴 Hometrainer',
  'MOUNTAIN_BIKING': '🚵 Mountainbike',
  'ROCK_CLIMBING': '🧗 Klettern',
  'SKIING': '⛷️ Ski',
  'CROSS_COUNTRY_SKIING': '⛷️ Langlauf',
  'SNOWBOARDING': '🏂 Snowboard',
  'SNOWSHOEING': '❄️ Schneeschuh',
  'SWIMMING': '🏊 Schwimmen',
  'SWIMMING_OPEN_WATER': '🏊 Schwimmen',
  'SWIMMING_POOL': '🏊 Schwimmen',
  'STRENGTH_TRAINING': '🏋️ Kraft',
  'YOGA': '🧘 Yoga',
  'OTHER': '💪 Training',
};

String activityLabel(String type) => _labels[type] ?? '💪 ${type.replaceAll('_', ' ').toLowerCase()}';

/// Liest Trainings, die Samsung Health an Health Connect weitergibt.
class WorkoutService {
  static final _health = Health();
  static bool _configured = false;

  static const _types = [
    HealthDataType.WORKOUT,
    HealthDataType.STEPS,
    HealthDataType.DISTANCE_DELTA,
    HealthDataType.TOTAL_CALORIES_BURNED,
  ];

  static Future<String?> ensureAccess() async {
    try {
      if (!_configured) {
        await _health.configure();
        _configured = true;
      }
      final status = await _health.getHealthConnectSdkStatus();
      if (status != HealthConnectSdkStatus.sdkAvailable) {
        await _health.installHealthConnect();
        return 'Health Connect ist auf diesem Handy nicht verfügbar oder muss aktualisiert werden.';
      }
      final perms = _types.map((_) => HealthDataAccess.READ).toList();
      final has = await _health.hasPermissions(_types, permissions: perms) ?? false;
      if (!has) {
        final ok = await _health.requestAuthorization(_types, permissions: perms);
        if (!ok) return 'Zugriff auf Trainings wurde nicht erlaubt.';
      }
      await _ensureHistory();
      return null;
    } catch (e) {
      return 'Health Connect: $e';
    }
  }

  /// Health Connect gibt ohne Zusatzrecht nur Daten ab 30 Tage vor der ersten Erlaubnis heraus.
  /// Für ältere Trainings braucht es „Vergangene Daten lesen“ (READ_HEALTH_DATA_HISTORY).
  static Future<void> _ensureHistory() async {
    try {
      if (!await _health.isHealthDataHistoryAvailable()) return;
      if (await _health.isHealthDataHistoryAuthorized()) return;
      await _health.requestHealthDataHistoryAuthorization();
    } catch (_) {}
  }

  /// false = ältere Daten (vor ca. 30 Tagen vor der ersten Erlaubnis) sind gesperrt
  static Future<bool> historyAllowed() async {
    try {
      if (!await _health.isHealthDataHistoryAvailable()) return true;
      return await _health.isHealthDataHistoryAuthorized();
    } catch (_) {
      return true;
    }
  }

  static Future<List<Workout>> load({int days = 90}) async {
    final end = DateTime.now();
    final start = end.subtract(Duration(days: days));
    final data = await _health.getHealthDataFromTypes(
      types: const [HealthDataType.WORKOUT],
      startTime: start,
      endTime: end,
    );
    final out = <Workout>[];
    final seen = <String>{};
    for (final p in data) {
      final v = p.value;
      if (v is! WorkoutHealthValue) continue;
      final id = p.uuid.isNotEmpty
          ? p.uuid
          : '${p.dateFrom.millisecondsSinceEpoch}-${v.workoutActivityType.name}';
      if (!seen.add(id)) continue;
      out.add(Workout(
        id: id,
        start: p.dateFrom,
        end: p.dateTo,
        type: v.workoutActivityType.name,
        source: p.sourceName,
        distance: v.totalDistance?.toDouble(),
        calories: v.totalEnergyBurned?.toInt(),
        steps: v.totalSteps?.toInt(),
      ));
    }
    out.sort((a, b) => b.start.compareTo(a.start));
    return out;
  }

  static const _ch = MethodChannel('unterwegs/health');

  /// GPS-Strecke des Trainings aus Health Connect (Samsung Health speichert sie mit,
  /// wenn das Training mit GPS aufgezeichnet wurde). Beim ersten Mal fragt Android nach
  /// der Freigabe. Leere Liste = keine Strecke vorhanden, null = Freigabe abgelehnt/Fehler.
  static Future<List<TrackPoint>?> route(DateTime a, DateTime b) async {
    try {
      final r = await _ch.invokeMethod<List<dynamic>>(
          'route', {'start': a.millisecondsSinceEpoch, 'end': b.millisecondsSinceEpoch});
      if (r == null) return null;
      return [
        for (final m in r.cast<Map>())
          TrackPoint(
            lat: (m['lat'] as num).toDouble(),
            lon: (m['lon'] as num).toDouble(),
            ele: (m['ele'] as num?)?.toDouble() ?? 0,
            time: DateTime.fromMillisecondsSinceEpoch((m['t'] as num).toInt()),
          ),
      ];
    } catch (_) {
      return null;
    }
  }

  static Future<double?> _sum(HealthDataType type, DateTime a, DateTime b) async {
    try {
      final d = await _health.getHealthDataFromTypes(types: [type], startTime: a, endTime: b);
      var sum = 0.0;
      for (final p in _health.removeDuplicates(d)) {
        final v = p.value;
        if (v is NumericHealthValue) sum += v.numericValue.toDouble();
      }
      return sum > 0 ? sum : null;
    } catch (_) {
      return null;
    }
  }

  /// Ergänzt fehlende Werte (Distanz, Kalorien, Schritte) aus den Einzelmessungen
  /// während des Trainings und holt die GPS-Strecke dazu.
  static Future<Tour> toTourFull(Workout w) async {
    final steps = w.steps ?? await stepsBetween(w.start, w.end);
    final t = toTour(w, steps: steps);
    t.importDistance ??= await _sum(HealthDataType.DISTANCE_DELTA, w.start, w.end);
    t.importCalories ??= (await _sum(HealthDataType.TOTAL_CALORIES_BURNED, w.start, w.end))?.round();
    final pts = await route(w.start, w.end);
    if (pts != null && pts.length >= 2) t.points.addAll(pts);
    return t;
  }

  static Future<int?> stepsBetween(DateTime a, DateTime b) async {
    try {
      return await _health.getTotalStepsInInterval(a, b);
    } catch (_) {
      return null;
    }
  }

  static Tour toTour(Workout w, {int? steps}) {
    final label = w.label.replaceFirst(RegExp(r'^\S+\s'), '');
    return Tour(
      id: 'hc_${w.start.millisecondsSinceEpoch}',
      created: w.start,
      title: '$label vom ${w.start.day}.${w.start.month}.${w.start.year}',
      finished: true,
      activity: w.type,
      source: w.source.contains('shealth') ? 'Samsung Health' : w.source,
      importId: w.id,
      importStart: w.start,
      importEnd: w.end,
      importDistance: w.distance,
      importCalories: w.calories,
      importSteps: steps ?? w.steps,
      mapType: const {'HIKING', 'WALKING', 'RUNNING', 'SNOWSHOEING', 'ROCK_CLIMBING'}.contains(w.type) ? 'hike' : 'trip',
    );
  }
}
