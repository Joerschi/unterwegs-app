import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Speichert Touren als JSON-Dateien auf dem Handy.
class TourStore {
  TourStore._();
  static final instance = TourStore._();

  /// zählt bei jedem Speichern/Löschen hoch – Listen (Tagebuch) laden sich dann neu
  final changes = ValueNotifier<int>(0);

  Future<Directory> _dir(String name) async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/$name');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// Zwischenspeicher: nur geänderte Dateien neu einlesen (schnelles Neuladen der Liste,
  /// auch während einer Aufzeichnung). Gespeicherte Objekte werden direkt übernommen,
  /// so arbeiten alle Bildschirme mit derselben Tour.
  final Map<String, (DateTime, Tour)> _cache = {};

  Future<List<Tour>> loadAll() async {
    final d = await _dir('tours');
    final tours = <Tour>[];
    final seen = <String>{};
    await for (final f in d.list()) {
      if (f is File && f.path.endsWith('.json')) {
        seen.add(f.path);
        try {
          final m = await f.lastModified();
          final c = _cache[f.path];
          if (c != null && c.$1 == m) {
            tours.add(c.$2);
            continue;
          }
          final t = Tour.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
          _cache[f.path] = (m, t);
          tours.add(t);
        } catch (_) {
          // defekte Datei überspringen
        }
      }
    }
    _cache.removeWhere((k, _) => !seen.contains(k));
    tours.sort((a, b) => b.created.compareTo(a.created));
    return tours;
  }

  /// gelöschte Tour-Objekte – ein verspätetes Speichern genau dieses Objekts (z. B. von der
  /// laufenden Aufzeichnung) darf die Tour nicht wieder auferstehen lassen.
  /// Ein neu angelegtes Objekt mit gleicher ID (Training nochmals übernommen) wird normal gespeichert.
  final _deleted = Expando<bool>();

  void markDeleted(Tour t) => _deleted[t] = true;

  Future<void> save(Tour t) async {
    if (_deleted[t] == true) return;
    final d = await _dir('tours');
    final tmp = File('${d.path}/${t.id}.json.tmp');
    await tmp.writeAsString(jsonEncode(t.toJson()));
    if (_deleted[t] == true) {
      if (await tmp.exists()) await tmp.delete();
      return;
    }
    final target = '${d.path}/${t.id}.json';
    await tmp.rename(target);
    try {
      _cache[target] = (await File(target).lastModified(), t);
    } catch (_) {}
    changes.value++;
  }

  /// Eine Tour frisch von der Festplatte lesen (null = gibt es nicht mehr)
  Future<Tour?> load(String id) async {
    try {
      final d = await _dir('tours');
      final f = File('${d.path}/$id.json');
      if (!await f.exists()) return null;
      // bewusst frisch von der Platte (für Abgleiche), nicht aus dem Zwischenspeicher
      return Tour.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> delete(Tour t) async {
    _deleted[t] = true;
    changes.value++;
    final d = await _dir('tours');
    final f = File('${d.path}/${t.id}.json');
    if (await f.exists()) await f.delete();
    for (final p in t.photos) {
      final pf = File(p.path);
      if (await pf.exists()) await pf.delete();
    }
  }

  /// Kopiert ein Foto in den App-Speicher und gibt den neuen Pfad zurück.
  Future<String> savePhotoBytes(List<int> bytes, String tourId) async {
    final d = await _dir('photos');
    final target = '${d.path}/${tourId}_${DateTime.now().microsecondsSinceEpoch}.jpg';
    await File(target).writeAsBytes(bytes);
    return target;
  }

  Future<String> importPhoto(String sourcePath, String tourId) async {
    final d = await _dir('photos');
    final target =
        '${d.path}/${tourId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(sourcePath).copy(target);
    return target;
  }
}

class WpSettings {
  String siteUrl;
  String user;
  String password;

  WpSettings({required this.siteUrl, required this.user, required this.password});

  bool get complete =>
      siteUrl.trim().isNotEmpty && user.trim().isNotEmpty && password.trim().isNotEmpty;

  static const _secure = FlutterSecureStorage();

  static Future<WpSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return WpSettings(
      siteUrl: prefs.getString('siteUrl') ?? 'https://howeverto.me',
      user: prefs.getString('wpUser') ?? '',
      password: await _secure.read(key: 'wpAppPassword') ?? '',
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('siteUrl', siteUrl.trim());
    await prefs.setString('wpUser', user.trim());
    await _secure.write(key: 'wpAppPassword', value: password.trim());
  }
}
