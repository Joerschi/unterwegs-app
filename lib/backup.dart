import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BackupResult {
  final int tours, diary, photos;

  /// true = Android hat nicht gemeldet, ob gespeichert wurde → nachfragen
  final bool unsure;
  BackupResult(this.tours, this.diary, this.photos, {this.unsure = false});
  @override
  String toString() => '$tours Touren, $diary Tagebuch-Einträge, $photos Fotos';
}

/// Sicherung: Touren, Tagebuch, eigene Fotos und Einstellungen als ZIP-Datei.
/// Das Anwendungspasswort wird aus Sicherheitsgründen nicht mitgesichert.
class Backup {
  static const _folders = ['tours', 'diary', 'photos'];
  static const _prefKeys = ['siteUrl', 'wpUser', 'appLock'];

  static Future<String> _base() async => (await getApplicationDocumentsDirectory()).path;

  static Future<(Uint8List, BackupResult)> _build() async {
    final base = await _base();
    final archive = Archive();
    var tours = 0, diary = 0, photos = 0;
    for (final folder in _folders) {
      final d = Directory('$base/$folder');
      if (!await d.exists()) continue;
      await for (final f in d.list()) {
        if (f is! File || f.path.endsWith('.tmp')) continue;
        final bytes = await f.readAsBytes();
        archive.addFile(ArchiveFile('$folder/${f.uri.pathSegments.last}', bytes.length, bytes));
        if (folder == 'tours') tours++;
        if (folder == 'diary') diary++;
        if (folder == 'photos') photos++;
      }
    }
    final prefs = await SharedPreferences.getInstance();
    final settings = <String, dynamic>{
      for (final k in _prefKeys)
        if (prefs.get(k) != null) k: prefs.get(k),
      'created': DateTime.now().toIso8601String(),
      'format': 1,
    };
    final sj = utf8.encode(jsonEncode(settings));
    archive.addFile(ArchiveFile('settings.json', sj.length, sj));
    final zip = ZipEncoder().encode(archive);
    if (zip == null) throw Exception('ZIP konnte nicht erstellt werden');
    return (Uint8List.fromList(zip), BackupResult(tours, diary, photos));
  }

  static String fileName() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'unterwegs-sicherung-${n.year}-${two(n.month)}-${two(n.day)}.zip';
  }

  static Future<void> markDone() => _markDone();

  static Future<void> _markDone() async =>
      (await SharedPreferences.getInstance()).setInt('lastBackup', DateTime.now().millisecondsSinceEpoch);

  static Future<DateTime?> lastBackup() async {
    final v = (await SharedPreferences.getInstance()).getInt('lastBackup');
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v);
  }

  /// Speichert die Sicherung an einem Ort nach Wahl (z. B. „Downloads“ oder Google Drive).
  static Future<BackupResult?> saveAs() async {
    final (bytes, res) = await _build();
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Sicherung speichern',
      fileName: fileName(),
      bytes: bytes,
    );
    // Manche Android-Versionen liefern auch nach erfolgreichem Speichern keinen Pfad.
    if (path == null) return BackupResult(res.tours, res.diary, res.photos, unsure: true);
    await _markDone();
    return res;
  }

  /// Teilt die Sicherung (Google Drive, E-Mail, Nearby Share …).
  static Future<BackupResult> share() async {
    final (bytes, res) = await _build();
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/${fileName()}');
    await f.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(f.path, mimeType: 'application/zip')], subject: 'Unterwegs-Sicherung');
    await _markDone();
    return res;
  }

  /// Liest eine Sicherung ein. Vorhandene Einträge mit gleichem Namen werden ersetzt,
  /// alles andere bleibt erhalten.
  static Future<BackupResult?> restore() async {
    final pick = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
    final file = pick?.files.single;
    if (file == null) return null;
    final bytes = file.bytes ?? (file.path != null ? await File(file.path!).readAsBytes() : null);
    if (bytes == null) return null;
    final archive = ZipDecoder().decodeBytes(bytes);
    if (archive.findFile('settings.json') == null) {
      throw const FormatException('Das ist keine Unterwegs-Sicherung.');
    }
    final base = await _base();
    final photoDir = '$base/photos';
    var tours = 0, diary = 0, photos = 0;

    // Fotopfade auf dieses Handy umschreiben
    String fixPaths(String json) => json.replaceAllMapped(
          RegExp(r'"path":"([^"]*?/photos/)([^"/]+)"'),
          (m) => '"path":"$photoDir/${m.group(2)}"',
        );

    for (final entry in archive) {
      if (!entry.isFile) continue;
      final name = entry.name;
      final folder = name.split('/').first;
      if (!_folders.contains(folder) || name.contains('..')) continue;
      final target = File('$base/$name');
      await target.parent.create(recursive: true);
      var data = entry.content as List<int>;
      if (name.endsWith('.json')) {
        data = utf8.encode(fixPaths(utf8.decode(data)));
      }
      await target.writeAsBytes(data);
      if (folder == 'tours') tours++;
      if (folder == 'diary') diary++;
      if (folder == 'photos') photos++;
    }

    final sf = archive.findFile('settings.json');
    if (sf != null) {
      final s = jsonDecode(utf8.decode(sf.content as List<int>)) as Map<String, dynamic>;
      final prefs = await SharedPreferences.getInstance();
      for (final k in _prefKeys) {
        final v = s[k];
        if (v is String) await prefs.setString(k, v);
        if (v is bool) await prefs.setBool(k, v);
      }
    }
    return BackupResult(tours, diary, photos);
  }
}

/// Sichern mit Rückfrage, falls Android den Erfolg nicht meldet.
/// Gibt true zurück, wenn gesichert wurde.
Future<bool> backupWithConfirm(BuildContext context) async {
  final r = await Backup.saveAs();
  if (r == null || !context.mounted) return false;
  if (r.unsure) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sicherung gespeichert?'),
        content: const Text('Hast du die Datei im Speichern-Fenster abgelegt?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Nein, abgebrochen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ja, gespeichert')),
        ],
      ),
    );
    if (ok != true) return false;
    await Backup.markDone();
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gesichert: $r')));
  }
  return true;
}
