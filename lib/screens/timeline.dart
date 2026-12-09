import 'dart:async';

import 'package:flutter/material.dart';

import '../diary.dart';
import '../format.dart';
import '../gallery.dart';
import '../models.dart';
import '../storage.dart';
import '../theme.dart';
import '../tour_actions.dart';
import '../tracker.dart';
import '../wordpress.dart';
import 'diary_entry.dart';
import 'import_workouts.dart';
import 'mass_import.dart';
import 'settings.dart';
import 'tour_detail.dart';
import 'tracking.dart';
import 'website_match.dart';

/// Ein Tag in der Zeitleiste: Tagebuch-Eintrag + Touren
class _Day {
  final String key;
  DiaryEntry entry;
  final List<Tour> tours = [];
  _Day(this.key, this.entry);
  DateTime get date => DateTime.parse(key);
}

enum _Filter { all, hike, moto, trip, entries, shared, private }

const _filterLabels = {
  _Filter.all: ('', 'Alle'),
  _Filter.hike: ('🥾', 'Wandern'),
  _Filter.moto: ('🏍️', 'Motorrad'),
  _Filter.trip: ('🌴', 'Urlaub'),
  _Filter.entries: ('📝', 'Einträge'),
  _Filter.shared: ('🌐', 'Online'),
  _Filter.private: ('🔒', 'Privat'),
};

/// Tagebuch und Touren in einer Zeitleiste.
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  List<_Day> _days = [];
  bool _loading = true;
  _Filter _filter = _Filter.all;
  String _query = '';
  /// über den Kalender gewählter Tag (nur diesen anzeigen)
  String? _onlyDay;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _reload();
    Tracker.instance.addListener(_trackerChanged);
    TourStore.instance.changes.addListener(_storeChanged);
  }

  @override
  void dispose() {
    Tracker.instance.removeListener(_trackerChanged);
    TourStore.instance.changes.removeListener(_storeChanged);
    _reloadTimer?.cancel();
    super.dispose();
  }

  Timer? _reloadTimer;

  /// Eine Tour wurde irgendwo gespeichert/gelöscht → Liste neu laden (gebündelt),
  /// damit nie ein veralteter Stand angezeigt oder zurückgespeichert wird.
  void _storeChanged() {
    _reloadTimer?.cancel();
    _reloadTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _reload();
    });
  }

  void _trackerChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _reload() async {
    final entries = await DiaryStore.instance.loadAll();
    final tours = await TourStore.instance.loadAll();
    final map = <String, _Day>{};
    for (final e in entries) {
      map[e.day] = _Day(e.day, e);
    }
    for (final t in tours) {
      final k = DiaryEntry.keyFor(t.stats.start ?? t.created);
      map.putIfAbsent(k, () => _Day(k, DiaryEntry(day: k))).tours.add(t);
    }
    final days = map.values.toList()..sort((a, b) => b.key.compareTo(a.key));
    for (final d in days) {
      d.tours.sort((a, b) => (a.stats.start ?? a.created).compareTo(b.stats.start ?? b.created));
    }
    if (!mounted) return;
    setState(() {
      _days = days;
      _loading = false;
    });
  }

  /// Stand auf der Webseite abfragen (veröffentlicht / Entwurf / gelöscht)
  Future<void> _syncStatus() async {
    final s = await WpSettings.load();
    if (!s.complete) return;
    final tours = _days.expand((d) => d.tours).where((t) => t.wpPostId != null).toList();
    if (tours.isEmpty) return;
    try {
      final st = await WpClient(s).statuses(tours.map((t) => t.wpPostId!).toList());
      for (final old in tours) {
        // frisch lesen – sonst würde ein veralteter Stand Änderungen überschreiben
        final t = await TourStore.instance.load(old.id);
        if (t == null || t.wpPostId != old.wpPostId) continue;
        final v = st[t.wpPostId];
        if (v == null || v == t.wpStatus) continue; // unbekannt oder unverändert
        if (v == 'missing' || v == 'trash') {
          // Beitrag gibt es nicht mehr
          t.wpPostId = null;
          t.wpLink = null;
          t.wpStatus = '';
          t.wpExisting = false;
        } else {
          t.wpStatus = v;
        }
        await TourStore.instance.save(t);
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _refresh() async {
    await _reload();
    await _syncStatus();
  }

  List<_Day> get _visible {
    final q = _query.toLowerCase().trim();
    final out = <_Day>[];
    for (final d in _days) {
      if (_onlyDay != null && d.key != _onlyDay) continue;
      final tours = d.tours.where((t) {
        switch (_filter) {
          case _Filter.hike:
            return t.mapType == 'hike';
          case _Filter.moto:
            return t.mapType == 'moto';
          case _Filter.trip:
            return t.mapType == 'trip';
          case _Filter.shared:
            return t.isShared;
          case _Filter.private:
            return !t.isShared;
          default:
            return true;
        }
      }).toList();
      final hasEntry = !d.entry.isEmpty;
      bool keep;
      switch (_filter) {
        case _Filter.all:
          keep = hasEntry || tours.isNotEmpty;
          break;
        case _Filter.entries:
          keep = hasEntry;
          break;
        case _Filter.private:
          keep = hasEntry || tours.isNotEmpty;
          break;
        default:
          keep = tours.isNotEmpty;
      }
      if (!keep) continue;
      if (q.isNotEmpty) {
        final hit = d.entry.text.toLowerCase().contains(q) ||
            tours.any((t) => t.displayTitle.toLowerCase().contains(q) || t.text.toLowerCase().contains(q));
        if (!hit) continue;
      }
      final v = _Day(d.key, d.entry);
      v.tours.addAll(_filter == _Filter.entries ? d.tours : tours);
      out.add(v);
    }
    return out;
  }

  Future<void> _openDay(DateTime day) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DiaryEntryScreen(day: day)));
    _reload();
  }

  Future<void> _openTour(Tour t) async {
    final tracker = Tracker.instance;
    final tour = tracker.tour?.id == t.id ? tracker.tour! : t;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => tour.finished ? TourDetailScreen(tour: tour) : TrackingScreen(tour: tour),
    ));
    _reload();
  }

  Future<void> _pickDay() async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: 'Tag wählen',
    );
    if (d == null) return;
    final key = DiaryEntry.keyFor(d);
    // Tag mit Touren/Einträgen → nur diesen Tag zeigen; leerer Tag → gleich Eintrag schreiben
    if (_days.any((x) => x.key == key)) {
      setState(() {
        _onlyDay = key;
        _filter = _Filter.all;
      });
    } else {
      _openDay(d);
    }
  }

  Future<void> _add() async {
    final tracker = Tracker.instance;
    if (tracker.recording && tracker.tour != null) return _openTour(tracker.tour!);
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.edit_note),
            title: const Text('Heute ins Tagebuch schreiben'),
            onTap: () => Navigator.pop(c, 'entry'),
          ),
          ListTile(
            leading: const Icon(Icons.play_circle_outline),
            title: const Text('Tour aufzeichnen'),
            subtitle: const Text('GPS-Strecke mit der App aufnehmen'),
            onTap: () => Navigator.pop(c, 'record'),
          ),
          ListTile(
            leading: const Text('🏍️', style: TextStyle(fontSize: 22)),
            title: const Text('Motorrad-Tour starten'),
            subtitle: const Text('Aufzeichnung + deine Moto-Start-Apps (Radio, Blitzer …)'),
            onTap: () => Navigator.pop(c, 'moto'),
          ),
          ListTile(
            leading: const Icon(Icons.favorite_outline),
            title: const Text('Training aus Samsung Health'),
            onTap: () => Navigator.pop(c, 'health'),
          ),
          ListTile(
            leading: const Icon(Icons.route_outlined),
            title: const Text('GPX-Dateien importieren'),
            subtitle: const Text('Relive, Komoot, Strava … auch viele auf einmal'),
            onTap: () => Navigator.pop(c, 'gpx'),
          ),
        ]),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'entry':
        await _openDay(DateTime.now());
        return;
      case 'health':
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ImportWorkoutsScreen()));
        break;
      case 'gpx':
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MassImportScreen()));
        break;
      case 'moto':
        await startMotoTour(context);
        break;
      case 'record':
        final t = Tour.create();
        await TourStore.instance.save(t);
        if (!mounted) return;
        await Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => TrackingScreen(tour: t, autoStart: true)));
        break;
    }
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final list = _visible;
    final recording = Tracker.instance.recording;
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                    hintText: 'Suchen', hintStyle: TextStyle(color: Colors.white54), border: InputBorder.none),
                onChanged: (v) => setState(() => _query = v),
              )
            : const Text('TAGEBUCH'),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              _query = '';
            }),
          ),
          IconButton(tooltip: 'Tag anzeigen', icon: const Icon(Icons.calendar_month_outlined), onPressed: _pickDay),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'match') {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WebsiteMatchScreen()));
                _reload();
              } else if (v == 'settings') {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'match', child: Text('Mit Webseite abgleichen')),
              PopupMenuItem(value: 'settings', child: Text('Einstellungen')),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: SizedBox(
            height: 60,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                for (final f in _Filter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Center(child: BrandChip(
                      emoji: _filterLabels[f]!.$1,
                      label: _filterLabels[f]!.$2,
                      selected: _filter == f,
                      onTap: () => setState(() {
                        _filter = f;
                        _onlyDay = null;
                      }),
                    )),
                  ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: Icon(recording ? Icons.directions_walk : Icons.add),
        label: Text(recording ? 'Laufende Tour' : 'Neu'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: list.isEmpty
                  ? ListView(children: [
                      const SizedBox(height: 120),
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            _days.isEmpty
                                ? 'Noch nichts hier.\nTippe auf „Neu“, um zu schreiben oder eine Tour anzulegen.'
                                : 'Nichts gefunden für diesen Filter.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ])
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                      itemCount: list.length + (_onlyDay != null ? 1 : 0),
                      itemBuilder: (context, idx) {
                        if (_onlyDay != null && idx == 0) {
                          final day = list.first.date;
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(children: [
                              InputChip(
                                avatar: const Icon(Icons.event, size: 18),
                                label: Text(fmtLongDate(day)),
                                onDeleted: () => setState(() => _onlyDay = null),
                              ),
                              const Spacer(),
                              TextButton.icon(
                                onPressed: () => _openDay(day),
                                icon: const Icon(Icons.edit_note),
                                label: const Text('Eintrag'),
                              ),
                            ]),
                          );
                        }
                        final i = _onlyDay != null ? idx - 1 : idx;
                        final d = list[i];
                        final showMonth = i == 0 || list[i - 1].key.substring(0, 7) != d.key.substring(0, 7);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showMonth)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
                                child: Text(
                                  fmtLongDate(d.date).split(', ').last.split(' ').skip(1).join(' ').toUpperCase(),
                                  style: Brand.kicker(size: 13),
                                ),
                              ),
                            _DayCard(
                              day: d,
                              onOpen: () => _openDay(d.date),
                              onTour: _openTour,
                              onDeleteTour: (t) async {
                                if (await deleteTour(context, t)) _reload();
                              },
                            ),
                          ],
                        );
                      },
                    ),
            ),
    );
  }
}

class _DayCard extends StatelessWidget {
  final _Day day;
  final VoidCallback onOpen;
  final void Function(Tour) onTour;
  final void Function(Tour) onDeleteTour;
  const _DayCard({required this.day, required this.onOpen, required this.onTour, required this.onDeleteTour});

  @override
  Widget build(BuildContext context) {
    final e = day.entry;
    final tt = Theme.of(context).textTheme;
    final photo = e.photos.isNotEmpty ? e.photos.first : null;
    final tourPhoto = photo == null
        ? day.tours.expand((t) => t.photos).cast<TourPhoto?>().firstWhere((_) => true, orElse: () => null)
        : null;
    final hasPhoto = photo != null || tourPhoto != null;
    final preview = e.text.trim().isNotEmpty ? e.text.trim().split('\n').first : '';
    // Ein Tag mit einer Tour (mit Fotos): die Tour bleibt die grosse Karte,
    // der Tagebuch-Eintrag erscheint als schlanke Zeile darunter.
    if (day.tours.length == 1 && day.tours.first.photos.isNotEmpty) {
      final hero = _TourHeroCard(
          tour: day.tours.first,
          mood: e.mood,
          onTap: () => onTour(day.tours.first),
          onLong: () => onDeleteTour(day.tours.first));
      if (preview.isEmpty && e.photos.isEmpty) return hero;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        hero,
        Transform.translate(
          offset: const Offset(0, -6),
          child: Card(
            clipBehavior: Clip.antiAlias,
            margin: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(children: [
                  if (photo != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                          width: 56, height: 56, child: PhotoThumb(assetId: photo.assetId, path: photo.path, size: 160)),
                    )
                  else
                    const SizedBox(width: 56, height: 56, child: Icon(Icons.menu_book_outlined)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('TAGEBUCH', style: Brand.kicker(size: 11)),
                      if (preview.isNotEmpty) Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis),
                      if (e.photos.isNotEmpty || (e.steps ?? 0) > 0)
                        Text(
                          [
                            if (e.photos.isNotEmpty) '📷 ${e.photos.length}',
                            if ((e.steps ?? 0) > 0) '👣 ${e.steps}',
                          ].join('   '),
                          style: tt.bodySmall,
                        ),
                    ]),
                  ),
                  const Icon(Icons.chevron_right),
                ]),
              ),
            ),
          ),
        ),
      ]);
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onOpen,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (hasPhoto)
            SizedBox(
              height: 150,
              width: double.infinity,
              child: Stack(fit: StackFit.expand, children: [
                PhotoThumb(assetId: photo?.assetId, path: photo?.path ?? tourPhoto?.path, size: 600),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xAA0F1012)],
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  bottom: 10,
                  right: 60,
                  child: Text(fmtLongDate(day.date),
                      style: Brand.headline(18, color: Colors.white).copyWith(letterSpacing: 0.3)),
                ),
                if (e.mood.isNotEmpty) Positioned(right: 10, bottom: 8, child: Sticker(e.mood, size: 44)),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!hasPhoto)
                Row(children: [
                  Expanded(child: Text(fmtLongDate(day.date), style: tt.titleSmall)),
                  if (e.mood.isNotEmpty) Sticker(e.mood, size: 34),
                ]),
              if (preview.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              if (e.steps != null || e.photos.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    [
                      if (e.photos.isNotEmpty) '📷 ${e.photos.length}',
                      if (e.steps != null) '👣 ${e.steps}',
                    ].join('   '),
                    style: tt.bodySmall,
                  ),
                ),
            ]),
          ),
          for (final t in day.tours) _TourRow(tour: t, onTap: () => onTour(t), onLong: () => onDeleteTour(t)),
          const SizedBox(height: 6),
        ]),
      ),
    );
  }
}

class _TourRow extends StatelessWidget {
  final Tour tour;
  final VoidCallback onTap;
  final VoidCallback onLong;
  const _TourRow({required this.tour, required this.onTap, required this.onLong});

  @override
  Widget build(BuildContext context) {
    final t = tour;
    final st = t.stats;
    final running = Tracker.instance.tour?.id == t.id && Tracker.instance.recording;
    final type = t.mapType == 'moto' ? '🏍️' : t.mapType == 'trip' ? '🌴' : '🥾';
    final (badge, badgeColor, badgeText) = running
        ? ('●', Colors.red, 'läuft')
        : t.wpExisting
            ? ('🔗', Brand.orange, 'eigener Beitrag')
            : t.wpStatus == 'publish'
                ? ('🌐', Colors.green, 'online')
                : t.isShared
                    ? ('✏️', Colors.amber.shade800, 'Entwurf')
                    : t.wpSuggestId != null
                        ? ('🔍', Colors.blue, 'Beitrag gefunden')
                        : ('🔒', Colors.grey, 'privat');
    return InkWell(
      onTap: onTap,
      onLongPress: onLong,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 2, 12, 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(10),
          border: const Border(left: BorderSide(color: Brand.orange, width: 3)),
        ),
        child: Row(children: [
          Text(type, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(
                [
                  if (st.distance > 0) fmtDistance(st.distance),
                  if (t.hasTrack && st.ascent > 0) '↑ ${st.ascent.round()} m',
                  if (st.moving.inMinutes > 0) fmtHours(st.moving),
                  if (!t.finished && !running) 'nicht beendet',
                ].join(' · '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text('$badge $badgeText',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: badgeColor)),
          ),
        ]),
      ),
    );
  }
}

/// Eine Tour als grosse Karte – wie ein Beitrag mit Vorschaubild.
class _TourHeroCard extends StatelessWidget {
  final Tour tour;
  final String mood;
  final VoidCallback onTap;
  final VoidCallback onLong;
  const _TourHeroCard({required this.tour, required this.mood, required this.onTap, required this.onLong});

  @override
  Widget build(BuildContext context) {
    final t = tour;
    final st = t.stats;
    final photo = t.photos.isNotEmpty ? t.photos.first : null;
    final type = t.mapType == 'moto' ? '🏍️ Motorrad' : t.mapType == 'trip' ? '🌴 Urlaub' : '🥾 Wandern';
    final running = Tracker.instance.tour?.id == t.id && Tracker.instance.recording;
    final (badge, color) = running
        ? ('● läuft', Colors.red)
        : t.wpExisting
            ? ('🔗 eigener Beitrag', Brand.orange)
            : t.wpStatus == 'publish'
                ? ('🌐 online', const Color(0xFF2E9E5B))
                : t.isShared
                    ? ('✏️ Entwurf', const Color(0xFFB7791F))
                    : t.wpSuggestId != null
                        ? ('🔍 Beitrag gefunden', const Color(0xFF1E88C9))
                        : ('🔒 privat', const Color(0xFF6B6F76));
    final facts = <String>[
      if (st.distance > 0) fmtDistance(st.distance),
      if (t.hasTrack && st.ascent > 0) '↑ ${st.ascent.round()} m',
      if (st.moving.inMinutes > 0) fmtHours(st.moving),
      if (t.importSteps != null && t.importSteps! > 0) '👣 ${t.importSteps}',
    ];

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLong,
        child: AspectRatio(
          aspectRatio: 4 / 3.4,
          child: Stack(fit: StackFit.expand, children: [
            if (photo != null)
              PhotoThumb(path: photo.path, size: 700)
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1F2A30), Color(0xFF0F1012)],
                  ),
                ),
                alignment: Alignment.center,
                child: Text(type.split(' ').first, style: const TextStyle(fontSize: 64)),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x55000000), Colors.transparent, Color(0xE60F1012)],
                  stops: [0, 0.35, 1],
                ),
              ),
            ),
            // oben: Art + Status
            Positioned(
              left: 12,
              right: 12,
              top: 12,
              child: Row(children: [
                _pill(type, Colors.black.withValues(alpha: 0.55), Colors.white),
                const Spacer(),
                _pill(badge, color.withValues(alpha: 0.9), Colors.white),
              ]),
            ),
            if (mood.isNotEmpty) Positioned(right: 12, top: 52, child: Sticker(mood, size: 52)),
            // unten: Datum, Titel, Zahlen
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  color: Brand.orange,
                  child: Text(fmtLongDate(st.start ?? t.created).toUpperCase(),
                      style: Brand.kicker(size: 10).copyWith(color: Colors.white)),
                ),
                const SizedBox(height: 6),
                Text(t.displayTitle.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Brand.headline(26, color: Colors.white).copyWith(height: 1.05)),
                if (facts.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final f in facts) _pill(f, Colors.white.withValues(alpha: 0.18), Colors.white),
                  ]),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _pill(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}
