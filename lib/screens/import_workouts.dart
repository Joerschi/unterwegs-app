import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../elevation.dart';
import '../format.dart';
import '../gpx.dart';
import '../models.dart';
import '../storage.dart';
import 'tour_detail.dart';
import '../workouts.dart';

/// Übernimmt Trainings aus Samsung Health (über Health Connect) ins Touren-Tagebuch.
class ImportWorkoutsScreen extends StatefulWidget {
  const ImportWorkoutsScreen({super.key});

  @override
  State<ImportWorkoutsScreen> createState() => _ImportWorkoutsScreenState();
}

class _ImportWorkoutsScreenState extends State<ImportWorkoutsScreen> {
  List<Workout> _all = [];
  Set<String> _imported = {};
  Map<String, Tour> _byImport = {};
  final Set<String> _selected = {};
  bool _loading = true;
  bool _onlyOutdoor = true;
  int _days = 90;
  String? _error;
  bool _busy = false;
  bool _history = true;

  static const _outdoor = {
    'HIKING', 'WALKING', 'RUNNING', 'BIKING', 'MOUNTAIN_BIKING', 'ROCK_CLIMBING', 'SKIING',
    'CROSS_COUNTRY_SKIING', 'SNOWBOARDING', 'SNOWSHOEING', 'SWIMMING_OPEN_WATER', 'OTHER',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final err = await WorkoutService.ensureAccess();
    if (err != null) {
      if (mounted) {
        setState(() {
          _error = err;
          _loading = false;
        });
      }
      return;
    }
    try {
      final w = await WorkoutService.load(days: _days);
      final hist = await WorkoutService.historyAllowed();
      final tours = await TourStore.instance.loadAll();
      if (!mounted) return;
      setState(() {
        _all = w;
        _history = hist;
        _imported = tours.map((t) => t.importId).whereType<String>().toSet();
        _byImport = {for (final t in tours) if (t.importId != null) t.importId!: t};
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Trainings konnten nicht gelesen werden: $e';
          _loading = false;
        });
      }
    }
  }

  List<Workout> get _list =>
      _onlyOutdoor ? _all.where((w) => _outdoor.contains(w.type)).toList() : _all;

  Future<void> _import() async {
    setState(() => _busy = true);
    var n = 0;
    Tour? last;
    for (final w in _all.where((w) => _selected.contains(w.id))) {
      last = await WorkoutService.toTourFull(w);
      if (last.hasTrack) {
        try {
          await ElevationService.correct(last);
        } catch (_) {}
      }
      await TourStore.instance.save(last);
      n++;
    }
    if (!mounted) return;
    // Ein Training → direkt weiter zur Tour (Text schreiben, Fotos, Beitrag erstellen)
    if (n == 1 && last != null) {
      final tour = last;
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => TourDetailScreen(tour: tour, askGpx: !tour.hasTrack)));
      return;
    }
    // Mehrere → zurück ins Tagebuch, dort sind sie jetzt drin
    if (n > 1) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('$n Trainings ins Touren-Tagebuch übernommen – tippe eine Tour an, um den Beitrag zu erstellen')));
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = false;
      _imported.addAll(_selected);
      _selected.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('$n ${n == 1 ? 'Training' : 'Trainings'} ins Touren-Tagebuch übernommen')));
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Aus Samsung Health'),
        actions: [
          PopupMenuButton<int>(
            tooltip: 'Zeitraum',
            icon: const Icon(Icons.date_range),
            onSelected: (d) {
              _days = d;
              _load();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 30, child: Text('Letzte 30 Tage')),
              PopupMenuItem(value: 90, child: Text('Letzte 90 Tage')),
              PopupMenuItem(value: 365, child: Text('Letztes Jahr')),
              PopupMenuItem(value: 1825, child: Text('Letzte 5 Jahre')),
            ],
          ),
        ],
      ),
      floatingActionButton: _selected.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _busy ? null : _import,
              icon: const Icon(Icons.download),
              label: Text(_selected.length == 1 ? 'Übernehmen & weiter' : '${_selected.length} übernehmen'),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      const Text(
                        'Tipp: In Samsung Health → Einstellungen → Health Connect die Synchronisation einschalten.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(onPressed: _load, child: const Text('Nochmals versuchen')),
                    ]),
                  ),
                )
              : Column(children: [
                  if (!_history && _days > 30)
                    Card(
                      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Ältere Trainings sind noch gesperrt',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          const Text('Health Connect gibt ohne Zusatz-Erlaubnis nur Trainings ab ca. 30 Tage '
                              'vor deiner ersten Freigabe heraus. Erlaube „Vergangene Daten lesen“, dann '
                              'kommen auch die älteren.'),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(
                              onPressed: _load,
                              icon: const Icon(Icons.history),
                              label: const Text('Ältere Daten freigeben'),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  SwitchListTile(
                    title: const Text('Nur Draussen-Aktivitäten'),
                    subtitle: Text('${list.length} von ${_all.length} Trainings'),
                    value: _onlyOutdoor,
                    onChanged: (v) => setState(() => _onlyOutdoor = v),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: list.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'Keine Trainings gefunden.\nIst in Samsung Health die Synchronisation mit Health Connect an?',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 96),
                            itemCount: list.length,
                            itemBuilder: (_, i) {
                              final w = list[i];
                              final done = _imported.contains(w.id);
                              if (done) {
                                // schon übernommen → antippen öffnet die Tour
                                return ListTile(
                                  leading: const Icon(Icons.check_circle, color: Colors.green),
                                  title: Text('${w.label} · ${fmtDate(w.start)}'),
                                  subtitle: const Text('Schon im Tagebuch – antippen zum Öffnen'),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () async {
                                    final t = _byImport[w.id] ??
                                        (await TourStore.instance.loadAll())
                                            .where((x) => x.importId == w.id)
                                            .firstOrNull;
                                    if (t == null || !context.mounted) return;
                                    Navigator.of(context).pushReplacement(
                                        MaterialPageRoute(builder: (_) => TourDetailScreen(tour: t)));
                                  },
                                );
                              }
                              return CheckboxListTile(
                                value: done || _selected.contains(w.id),
                                onChanged: done
                                    ? null
                                    : (v) => setState(() {
                                          if (v == true) {
                                            _selected.add(w.id);
                                          } else {
                                            _selected.remove(w.id);
                                          }
                                        }),
                                title: Text('${w.label} · ${fmtDate(w.start)}'),
                                subtitle: Text([
                                  '${w.start.hour}:${w.start.minute.toString().padLeft(2, '0')} Uhr',
                                  fmtHours(w.end.difference(w.start)),
                                  if (w.distance != null && w.distance! > 0) fmtDistance(w.distance!),
                                  if (w.calories != null && w.calories! > 0) '${w.calories} kcal',
                                  if (done) 'schon übernommen',
                                ].join(' · ')),
                              );
                            },
                          ),
                  ),
                ]),
    );
  }
}

/// GPX-Datei auswählen und einlesen. Gibt null zurück, wenn abgebrochen.
Future<(List<TrackPoint>, String?, int?)?> pickGpx(BuildContext context) async {
  final res = await FilePicker.platform.pickFiles(type: FileType.any);
  final path = res?.files.single.path;
  if (path == null) return null;
  try {
    final xml = await File(path).readAsString();
    final pts = Gpx.parse(xml);
    if (pts.length < 2) throw const FormatException('keine Trackpunkte gefunden');
    return (pts, Gpx.name(xml), Gpx.steps(xml));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Das ist keine lesbare GPX-Datei ($e).')));
    }
    return null;
  }
}

/// Neue Touren aus einer oder mehreren GPX-Dateien (z. B. aus Relive, Komoot, Strava)
Future<List<Tour>> importGpxAsTours(BuildContext context) async {
  final res = await FilePicker.platform.pickFiles(type: FileType.any, allowMultiple: true);
  if (res == null) return [];
  final existing = (await TourStore.instance.loadAll())
      .where((t) => t.points.isNotEmpty)
      .map((t) => t.points.first.time.millisecondsSinceEpoch)
      .toSet();
  final out = <Tour>[];
  var skipped = 0, failed = 0;
  for (final f in res.files) {
    if (f.path == null) continue;
    try {
      final xml = await File(f.path!).readAsString();
      final pts = Gpx.parse(xml);
      if (pts.length < 2) {
        failed++;
        continue;
      }
      if (existing.contains(pts.first.time.millisecondsSinceEpoch)) {
        skipped++;
        continue;
      }
      final t = Tour(
        id: 'gpx_${DateTime.now().microsecondsSinceEpoch}',
        created: pts.first.time,
        title: Gpx.name(xml) ?? '',
        points: pts,
        finished: true,
        source: 'GPX',
        importSteps: Gpx.steps(xml),
      );
      try {
        await ElevationService.correct(t);
      } catch (_) {}
      await TourStore.instance.save(t);
      out.add(t);
    } catch (_) {
      failed++;
    }
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text([
        '${out.length} ${out.length == 1 ? 'Tour' : 'Touren'} importiert',
        if (skipped > 0) '$skipped schon vorhanden',
        if (failed > 0) '$failed nicht lesbar',
      ].join(' · ')),
    ));
  }
  return out;
}
