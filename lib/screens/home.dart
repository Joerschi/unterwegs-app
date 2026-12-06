import 'package:flutter/material.dart';

import '../format.dart';
import '../models.dart';
import '../storage.dart';
import '../tracker.dart';
import '../workouts.dart';
import '../tour_actions.dart';
import 'import_workouts.dart';
import 'settings.dart';
import 'tour_detail.dart';
import 'tracking.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Tour> _tours = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final tours = await TourStore.instance.loadAll();
    if (!mounted) return;
    setState(() {
      _tours = tours;
      _loading = false;
    });
  }

  Future<void> _open(Tour t) async {
    final tracker = Tracker.instance;
    // laufende Tour: die Instanz des Trackers verwenden
    final tour = tracker.tour?.id == t.id ? tracker.tour! : t;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          tour.finished ? TourDetailScreen(tour: tour) : TrackingScreen(tour: tour),
    ));
    _reload();
  }

  Future<void> _newTour() async {
    final tracker = Tracker.instance;
    if (tracker.recording && tracker.tour != null) {
      return _open(tracker.tour!);
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.play_circle_outline),
            title: const Text('Jetzt aufzeichnen'),
            subtitle: const Text('GPS-Strecke mit der App aufnehmen'),
            onTap: () => Navigator.pop(c, 'record'),
          ),
          ListTile(
            leading: const Icon(Icons.favorite_outline),
            title: const Text('Aus Samsung Health'),
            subtitle: const Text('Training von heute oder früher übernehmen'),
            onTap: () => Navigator.pop(c, 'health'),
          ),
          ListTile(
            leading: const Icon(Icons.route_outlined),
            title: const Text('GPX-Datei importieren'),
            subtitle: const Text('z. B. aus Relive, Komoot, Strava'),
            onTap: () => Navigator.pop(c, 'gpx'),
          ),
        ]),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'health') {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ImportWorkoutsScreen()));
      _reload();
      return;
    }
    if (choice == 'gpx') {
      final tours = await importGpxAsTours(context);
      await _reload();
      if (tours.length == 1 && mounted) _open(tours.first);
      return;
    }
    final t = Tour.create();
    await TourStore.instance.save(t);
    if (!mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => TrackingScreen(tour: t, autoStart: true)));
    _reload();
  }

  Future<void> _delete(Tour t) async {
    if (await deleteTour(context, t)) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('TOUREN'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Importieren',
            icon: const Icon(Icons.download_outlined),
            onSelected: (v) async {
              if (v == 'health') {
                await Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const ImportWorkoutsScreen()));
                _reload();
              } else {
                final tours = await importGpxAsTours(context);
                await _reload();
                if (tours.length == 1 && mounted) _open(tours.first);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'health',
                child: ListTile(
                  leading: Icon(Icons.favorite_outline),
                  title: Text('Trainings aus Samsung Health'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'gpx',
                child: ListTile(
                  leading: Icon(Icons.route_outlined),
                  title: Text('GPX-Dateien (Relive, Komoot …)'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Einstellungen',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      floatingActionButton: ListenableBuilder(
        listenable: Tracker.instance,
        builder: (context, _) => FloatingActionButton.extended(
          onPressed: _newTour,
          icon: Icon(Tracker.instance.recording ? Icons.directions_walk : Icons.add),
          label: Text(Tracker.instance.recording ? 'Laufende Tour' : 'Neue Tour'),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _tours.isEmpty
              ? const _Empty()
              : RefreshIndicator(
                  onRefresh: _reload,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                    itemCount: _tours.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final t = _tours[i];
                      final st = t.stats;
                      final running = Tracker.instance.tour?.id == t.id &&
                          Tracker.instance.recording;
                      return Dismissible(
                        key: ValueKey(t.id),
                        direction: DismissDirection.endToStart,
                        confirmDismiss: (_) async {
                          final ok = await deleteTour(context, t);
                          if (ok) _reload();
                          return false;
                        },
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 24),
                          decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.error,
                              borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.delete_outline, color: Colors.white),
                        ),
                        child: Card(
                        child: ListTile(
                          onTap: () => _open(t),
                          onLongPress: () => _delete(t),
                          leading: CircleAvatar(
                            child: t.activity.isNotEmpty && !running
                                ? Text(activityLabel(t.activity).split(' ').first)
                                : Icon(running
                                    ? Icons.fiber_manual_record
                                    : t.wpPostId != null
                                        ? Icons.cloud_done_outlined
                                        : Icons.terrain),
                          ),
                          title: Text(t.displayTitle),
                          subtitle: Text([
                            fmtDate(t.created),
                            fmtDistance(st.distance),
                            if (t.hasTrack) '↑ ${st.ascent.round()} m' else fmtHours(st.duration),
                            if (t.photos.isNotEmpty) '${t.photos.length} Fotos',
                            if (running) 'läuft'
                            else if (!t.finished) 'nicht beendet'
                            else if (t.wpPostId != null) 'auf der Webseite',
                          ].join(' · ')),
                          trailing: const Icon(Icons.chevron_right),
                        ),
                      ));
                    },
                  ),
                ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.terrain, size: 72, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text('Noch keine Touren', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Tippe auf „Neue Tour“, um eine Wanderung aufzuzeichnen. '
              'Verbinde vorher oben rechts deine Webseite.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
