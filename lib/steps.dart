import 'package:health/health.dart';

/// Schritte aus Health Connect. Samsung Health liefert dorthin,
/// wenn in Samsung Health → Einstellungen → Health Connect die Synchronisation an ist.
class StepsService {
  static final _health = Health();
  static bool _configured = false;
  static bool _authorized = false;

  static Future<void> _configure() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  /// Gibt eine Fehlermeldung zurück oder null, wenn alles bereit ist.
  static Future<String?> ensureAccess({bool ask = true}) async {
    try {
      await _configure();
      final status = await _health.getHealthConnectSdkStatus();
      if (status != HealthConnectSdkStatus.sdkAvailable) {
        if (ask) await _health.installHealthConnect();
        return 'Health Connect ist auf diesem Handy nicht verfügbar oder muss aktualisiert werden.';
      }
      if (_authorized) return null;
      final types = [HealthDataType.STEPS];
      final perms = [HealthDataAccess.READ];
      final has = await _health.hasPermissions(types, permissions: perms) ?? false;
      if (has) {
        _authorized = true;
        return null;
      }
      if (!ask) return 'Schritte noch nicht freigegeben.';
      final ok = await _health.requestAuthorization(types, permissions: perms);
      _authorized = ok;
      return ok ? null : 'Zugriff auf Schritte wurde nicht erlaubt.';
    } catch (e) {
      return 'Health Connect: $e';
    }
  }

  static Future<int?> between(DateTime start, DateTime end, {bool ask = false}) async {
    if (await ensureAccess(ask: ask) != null) return null;
    try {
      return await _health.getTotalStepsInInterval(start, end);
    } catch (_) {
      return null;
    }
  }

  static Future<int?> forDay(DateTime day, {bool ask = false}) {
    final start = DateTime(day.year, day.month, day.day);
    var end = start.add(const Duration(days: 1));
    final now = DateTime.now();
    if (end.isAfter(now)) end = now;
    return between(start, end, ask: ask);
  }
}
