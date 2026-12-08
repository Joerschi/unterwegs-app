import 'package:flutter/material.dart';

import 'elevation.dart';
import 'format.dart';
import 'radio.dart';
import 'screens/tracking.dart';
import 'system.dart';
import 'models.dart';
import 'storage.dart';
import 'tracker.dart';
import 'wordpress.dart';
import 'workouts.dart';

/// Tour löschen – optional auch den Beitrag auf der Webseite in den Papierkorb.
Future<bool> deleteTour(BuildContext context, Tour t) async {
  var alsoWeb = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        title: const Text('Tour löschen?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('„${t.displayTitle}“ und ihre Fotos werden vom Handy gelöscht.'),
          if (t.wpPostId != null && t.wpExisting)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Dein eigener Beitrag auf der Webseite bleibt unverändert.'),
            ),
          if (t.wpPostId != null && !t.wpExisting)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: alsoWeb,
              onChanged: (v) => setS(() => alsoWeb = v ?? false),
              title: const Text('Auch den Beitrag auf howeverto.me in den Papierkorb legen'),
            ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Löschen')),
        ],
      ),
    ),
  );
  if (ok != true) return false;
  if (alsoWeb && t.wpPostId != null) {
    try {
      await WpClient(await WpSettings.load()).trashPost(t.wpPostId!);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Beitrag konnte nicht gelöscht werden: $e')));
      }
    }
  }
  final tr = Tracker.instance.tour;
  if (tr != null && tr.id == t.id) {
    TourStore.instance.markDeleted(tr);
    await Tracker.instance.stop();
  }
  await TourStore.instance.delete(t);
  return true;
}

/// Zeigt die Trainings aus Samsung Health eines Tages zur Auswahl.
Future<Workout?> pickWorkout(BuildContext context, DateTime day) async {
  final err = await WorkoutService.ensureAccess();
  if (err != null) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
    return null;
  }
  final all = await WorkoutService.load(days: DateTime.now().difference(day).inDays + 2);
  final list = all
      .where((w) => w.start.year == day.year && w.start.month == day.month && w.start.day == day.day)
      .toList();
  if (!context.mounted) return null;
  return showModalBottomSheet<Workout>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: list.isEmpty
          ? Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              child: Text(
                'Keine Trainings am ${fmtDate(day)} gefunden.\n\n'
                'Ist das Training in Samsung Health gespeichert und die Synchronisation mit '
                'Health Connect eingeschaltet? Manchmal dauert es ein paar Minuten, bis es ankommt.',
              ),
            )
          : ListView(
              shrinkWrap: true,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text('Training vom ${fmtDate(day)} wählen',
                      style: Theme.of(c).textTheme.titleMedium),
                ),
                for (final w in list)
                  ListTile(
                    leading: Text(w.label.split(' ').first, style: const TextStyle(fontSize: 26)),
                    title: Text(w.label.replaceFirst(RegExp(r'^\S+\s'), '')),
                    subtitle: Text([
                      '${w.start.hour}:${w.start.minute.toString().padLeft(2, '0')}–'
                          '${w.end.hour}:${w.end.minute.toString().padLeft(2, '0')} Uhr',
                      if (w.distance != null && w.distance! > 0) fmtDistance(w.distance!),
                      if (w.calories != null && w.calories! > 0) '${w.calories} kcal',
                    ].join(' · ')),
                    onTap: () => Navigator.pop(c, w),
                  ),
              ],
            ),
    ),
  );
}

/// Übernimmt die Daten eines Trainings in eine bestehende Tour.
Future<void> applyWorkout(Tour t, Workout w) async {
  final full = await WorkoutService.toTourFull(w);
  t.importId = w.id;
  t.importStart = w.start;
  t.importEnd = w.end;
  t.importDistance = full.importDistance;
  t.importCalories = full.importCalories;
  t.importSteps = full.importSteps;
  // Strecke aus Samsung Health übernehmen, wenn die Tour noch keine eigene hat
  if (!t.hasTrack && full.points.length >= 2) {
    t.points.addAll(full.points);
    try {
      await ElevationService.correct(t);
    } catch (_) {}
  }
  if (t.activity.isEmpty) t.activity = w.type;
  if (t.source.isEmpty) t.source = 'Samsung Health';
  t.finished = true;
  await TourStore.instance.save(t);
}


/// Motorrad-Tour starten und die Moto-Start-Apps öffnen (Radio, Blitzer …).
Future<void> startMotoTour(BuildContext context) async {
  final tracker = Tracker.instance;
  Tour t;
  if (tracker.recording && tracker.tour != null) {
    t = tracker.tour!;
  } else {
    t = Tour.create()..mapType = 'moto';
    await TourStore.instance.save(t);
    final err = await tracker.start(t);
    if (err != null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      }
      return;
    }
  }
  if (!context.mounted) return;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrackingScreen(tour: t)));
  // eingebautes Radio: Stream direkt in der App
  final radio = await UwRadio.enabled();
  if (radio) UwRadio.instance.play();
  final apps = await SystemService.motoApps();
  if (apps.isNotEmpty) {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    // mit eingebautem Radio keine Play-Taste senden – sonst startet eine zweite Musik-App
    final play = radio ? 0 : await SystemService.motoPlayDelay();
    await SystemService.launch(apps.map((a) => a['package']!).toList(), playAfterMs: play * 1000);
  }
}
