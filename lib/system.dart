import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InstalledApp {
  final String package;
  final String label;
  final Uint8List? icon;
  InstalledApp(this.package, this.label, this.icon);
}

class SystemChecks {
  final bool gps, permission, battery, notifications;
  SystemChecks(this.gps, this.permission, this.battery, this.notifications);
  bool get allOk => gps && permission && battery && notifications;
}

/// Verbindung zu Android: Prüfungen, Apps auflisten/starten, Einstellungen öffnen.
class SystemService {
  static const _ch = MethodChannel('unterwegs/system');

  static Future<SystemChecks> checks() async {
    try {
      final m = Map<String, dynamic>.from(await _ch.invokeMethod('checks') as Map);
      bool b(String k) => m[k] == true;
      return SystemChecks(b('gps'), b('permission'), b('battery'), b('notifications'));
    } catch (_) {
      return SystemChecks(false, false, false, false);
    }
  }

  static Future<List<InstalledApp>> apps() async {
    final list = await _ch.invokeMethod('apps') as List;
    return list.map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      final icon = m['icon'];
      return InstalledApp(
        m['package'] as String,
        m['label'] as String,
        icon is Uint8List && icon.isNotEmpty ? icon : null,
      );
    }).toList();
  }

  static Future<bool> launch(List<String> packages, {int playAfterMs = 0}) async {
    if (packages.isEmpty) return false;
    try {
      return (await _ch.invokeMethod('launch', {'packages': packages, 'playAfterMs': playAfterMs})) == true;
    } catch (_) {
      return false;
    }
  }

  /// Über „Teilen → Unterwegs“ empfangene Dateien (Pfade im Cache), einmalig abholen
  static Future<List<String>> takeShared() async {
    try {
      return ((await _ch.invokeMethod<List<dynamic>>('takeShared')) ?? []).cast<String>();
    } catch (_) {
      return [];
    }
  }

  /// true = App wurde gerade bewusst geöffnet (nicht aus „Zuletzt verwendet“ wiederhergestellt)
  static Future<bool> freshLaunch() async {
    try {
      return (await _ch.invokeMethod('freshLaunch')) != false;
    } catch (_) {
      return true;
    }
  }

  /// Startabsicht verbrauchen, damit ein Widget-Klick nicht doppelt ausgeführt wird
  static Future<void> consumeLaunch() async {
    try {
      await _ch.invokeMethod('consumeIntent');
    } catch (_) {}
  }

  static Future<void> open(String what) async {
    try {
      await _ch.invokeMethod(what);
    } catch (_) {}
  }

  // ---- Moto-Start: Apps, die mit einer Motorrad-Tour starten ----
  static Future<List<Map<String, String>>> motoApps() async {
    final raw = (await SharedPreferences.getInstance()).getString('motoApps');
    if (raw == null) return [];
    return (jsonDecode(raw) as List).map((e) => Map<String, String>.from(e as Map)).toList();
  }

  /// „Play“ automatisch senden (Sekunden nach dem Start, 0 = aus)
  static Future<int> motoPlayDelay() async => (await SharedPreferences.getInstance()).getInt('motoPlay') ?? 4;

  static Future<void> setMotoPlayDelay(int s) async => (await SharedPreferences.getInstance()).setInt('motoPlay', s);

  static Future<void> saveMotoApps(List<Map<String, String>> apps) async =>
      (await SharedPreferences.getInstance()).setString('motoApps', jsonEncode(apps));
}
