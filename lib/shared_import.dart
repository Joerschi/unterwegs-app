import 'dart:io';

import 'package:flutter/material.dart';

import 'elevation.dart';
import 'format.dart';
import 'gpx.dart';
import 'models.dart';
import 'screens/tour_detail.dart';
import 'storage.dart';
import 'system.dart';

/// Verarbeitet GPX-Dateien, die über „Teilen → Unterwegs“ kommen (z. B. aus Samsung Health):
/// passt die Strecke zu einer vorhandenen Tour ohne Strecke (gleiche Zeit) – sonst neue Tour.
class SharedImport {
  static bool _busy = false;

  static Future<void> check(BuildContext context) async {
    if (_busy) return;
    _busy = true;
    try {
      final files = await SystemService.takeShared();
      if (files.isEmpty) return;
      Tour? lastTour;
      var n = 0;
      for (final path in files) {
        final t = await _import(path);
        if (t != null) {
          lastTour = t;
          n++;
        }
      }
      if (!context.mounted) return;
      if (n == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Die geteilte Datei ist keine lesbare GPX-Datei.')));
        return;
      }
      if (n == 1 && lastTour != null) {
        final st = lastTour.stats;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Strecke übernommen: ${fmtDistance(st.distance)} · ↑ ${st.ascent.round()} m')));
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TourDetailScreen(tour: lastTour!)));
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$n Strecken ins Tagebuch übernommen')));
      }
    } finally {
      _busy = false;
    }
  }

  static Future<Tour?> _import(String path) async {
    try {
      final xml = await File(path).readAsString();
      final pts = Gpx.parse(xml);
      if (pts.length < 2) return null;
      final a = pts.first.time, b = pts.last.time;
      final tours = await TourStore.instance.loadAll();

      // 1) Tour ohne Strecke, deren Training zeitlich passt (z. B. aus Samsung Health übernommen)
      Tour? match;
      var best = Duration.zero;
      for (final t in tours.where((t) => !t.hasTrack)) {
        final s = t.importStart ?? t.created;
        final e = t.importEnd ?? s;
        final from = s.isAfter(a) ? s : a;
        final to = e.isBefore(b) ? e : b;
        final overlap = to.difference(from);
        final near = (s.difference(a)).abs() < const Duration(minutes: 15);
        if (overlap > best || (match == null && near)) {
          match = t;
          if (overlap > best) best = overlap;
        }
      }
      // 2) schon dieselbe Strecke drin → nichts doppelt anlegen
      final dup = tours.where((t) =>
          t.hasTrack && (t.points.first.time.difference(a)).abs() < const Duration(minutes: 3));
      if (match == null && dup.isNotEmpty) return dup.first;

      final t = match ??
          Tour(
            id: 'gpx_${a.millisecondsSinceEpoch}',
            created: a,
            title: (Gpx.name(xml) ?? '').trim(),
            finished: true,
            source: 'GPX',
            mapType: Tour.guessType(pts),
          );
      t.points
        ..clear()
        ..addAll(pts);
      final steps = Gpx.steps(xml);
      if (steps != null) t.importSteps = steps;
      try {
        await ElevationService.correct(t);
      } catch (_) {}
      await TourStore.instance.save(t);
      return t;
    } catch (_) {
      return null;
    } finally {
      try {
        await File(path).delete();
      } catch (_) {}
    }
  }
}
