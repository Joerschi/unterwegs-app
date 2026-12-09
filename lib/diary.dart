import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Ein Foto im Tagebuch: entweder ein Verweis auf die Galerie (assetId)
/// oder eine eigene Kopie (path, z. B. direkt mit der Kamera aufgenommen).
class DiaryPhoto {
  String? assetId;
  String? path;
  String caption;

  DiaryPhoto({this.assetId, this.path, this.caption = ''});

  Map<String, dynamic> toJson() => {'assetId': assetId, 'path': path, 'caption': caption};

  factory DiaryPhoto.fromJson(Map<String, dynamic> j) => DiaryPhoto(
        assetId: j['assetId'] as String?,
        path: j['path'] as String?,
        caption: (j['caption'] as String?) ?? '',
      );
}

const moods = ['😄', '🙂', '😐', '😕', '😢', '😴', '🤩', '🏔️'];

class DiaryEntry {
  /// yyyy-mm-dd
  final String day;
  String text;
  String mood;
  int? steps;
  final List<DiaryPhoto> photos;
  DateTime updated;

  DiaryEntry({
    required this.day,
    this.text = '',
    this.mood = '',
    this.steps,
    List<DiaryPhoto>? photos,
    DateTime? updated,
  })  : photos = photos ?? [],
        updated = updated ?? DateTime.now();

  DateTime get date => DateTime.parse(day);

  bool get isEmpty => text.trim().isEmpty && mood.isEmpty && photos.isEmpty;

  static String keyFor(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
        'day': day,
        'text': text,
        'mood': mood,
        'steps': steps,
        'photos': photos.map((p) => p.toJson()).toList(),
        'updated': updated.millisecondsSinceEpoch,
      };

  factory DiaryEntry.fromJson(Map<String, dynamic> j) => DiaryEntry(
        day: j['day'] as String,
        text: (j['text'] as String?) ?? '',
        mood: (j['mood'] as String?) ?? '',
        steps: j['steps'] as int?,
        photos: ((j['photos'] as List?) ?? [])
            .map((p) => DiaryPhoto.fromJson(p as Map<String, dynamic>))
            .toList(),
        updated: DateTime.fromMillisecondsSinceEpoch((j['updated'] as int?) ?? 0),
      );
}

const _weekdays = ['Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag', 'Sonntag'];
const _months = [
  'Januar', 'Februar', 'März', 'April', 'Mai', 'Juni',
  'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'
];

String fmtLongDate(DateTime d) => '${_weekdays[d.weekday - 1]}, ${d.day}. ${_months[d.month - 1]} ${d.year}';

/// Tagebuch-Einträge, je eine JSON-Datei pro Tag – nur auf dem Handy.
class DiaryStore {
  DiaryStore._();
  static final instance = DiaryStore._();

  Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/diary');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<List<DiaryEntry>> loadAll() async {
    final d = await _dir();
    final out = <DiaryEntry>[];
    await for (final f in d.list()) {
      if (f is File && f.path.endsWith('.json')) {
        try {
          out.add(DiaryEntry.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>));
        } catch (_) {}
      }
    }
    out.sort((a, b) => b.day.compareTo(a.day));
    return out;
  }

  Future<DiaryEntry> load(DateTime day) async {
    final key = DiaryEntry.keyFor(day);
    final f = File('${(await _dir()).path}/$key.json');
    if (await f.exists()) {
      try {
        return DiaryEntry.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
      } catch (_) {}
    }
    return DiaryEntry(day: key);
  }

  Future<void> save(DiaryEntry e) async {
    final d = await _dir();
    final f = File('${d.path}/${e.day}.json');
    if (e.isEmpty && e.steps == null) {
      if (await f.exists()) await f.delete();
      return;
    }
    e.updated = DateTime.now();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(e.toJson()));
    await tmp.rename(f.path);
  }

  /// Eintrag auf einen anderen Tag verschieben. Gibt es dort schon einen Eintrag,
  /// werden Text und Fotos angehängt. Liefert den Eintrag am neuen Tag.
  Future<DiaryEntry> move(DiaryEntry e, DateTime newDay) async {
    final target = await load(newDay);
    if (target.day == e.day) return e;
    if (e.text.trim().isNotEmpty) {
      target.text = target.text.trim().isEmpty ? e.text : '${target.text.trim()}\n\n${e.text.trim()}';
    }
    if (target.mood.isEmpty) target.mood = e.mood;
    target.photos.addAll(e.photos);
    // Schritte gehören zum Tag – nicht mitnehmen
    await save(target);
    final f = File('${(await _dir()).path}/${e.day}.json');
    if (await f.exists()) await f.delete();
    return target;
  }

  Future<void> delete(DiaryEntry e) async {
    final f = File('${(await _dir()).path}/${e.day}.json');
    if (await f.exists()) await f.delete();
    // Fotos nur löschen, wenn kein anderer Eintrag sie noch verwendet
    final used = <String>{
      for (final o in await loadAll())
        for (final p in o.photos)
          if (p.path != null) p.path!,
    };
    for (final p in e.photos) {
      if (p.path != null && !used.contains(p.path)) {
        final pf = File(p.path!);
        if (await pf.exists()) await pf.delete();
      }
    }
  }
}
