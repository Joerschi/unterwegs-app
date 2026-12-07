import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../radio.dart';
import '../elevation.dart';
import '../format.dart';
import '../models.dart';
import '../photos.dart';
import '../storage.dart';
import '../tracker.dart';
import '../widgets/tour_map.dart';
import 'tour_detail.dart';
import '../tour_actions.dart';

class TrackingScreen extends StatefulWidget {
  final Tour tour;
  final bool autoStart;
  const TrackingScreen({super.key, required this.tour, this.autoStart = false});

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  final tracker = Tracker.instance;
  Timer? _tick;
  bool _follow = true;
  bool _finishing = false;

  bool get _isThisTour => tracker.tour?.id == widget.tour.id;
  bool get _recording => _isThisTour && tracker.recording;

  @override
  void initState() {
    super.initState();
    tracker.addListener(_changed);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _recording) setState(() {});
    });
    if (widget.autoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void dispose() {
    tracker.removeListener(_changed);
    _tick?.cancel();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _start() async {
    if (tracker.recording && !_isThisTour) {
      _snack('Es läuft bereits eine andere Aufzeichnung.');
      return;
    }
    final err = await tracker.start(widget.tour);
    if (err != null && mounted) _snack(err);
  }

  Future<void> _photo() async {
    try {
      final p = await addPhoto(widget.tour);
      if (p != null && mounted) {
        _snack(p.lat != null ? 'Foto gespeichert 📍' : 'Foto gespeichert (ohne Standort)');
        setState(() {});
      }
    } catch (e) {
      if (mounted) _snack('Foto fehlgeschlagen: $e');
    }
  }

  Future<void> _finish() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Tour beenden?'),
        content: const Text('Die Aufzeichnung wird gestoppt. Danach kannst du den Beitrag schreiben.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Weiter wandern')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Beenden')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _finishing = true);
    if (_isThisTour) await tracker.stop();
    await UwRadio.instance.stop();
    final t = widget.tour;
    t.finished = true;
    try {
      await ElevationService.correct(t);
    } catch (_) {
      // offline oder ausserhalb der Schweiz: GPS-Höhen behalten
    }
    await TourStore.instance.save(t);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => TourDetailScreen(tour: t)));
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tour;
    final st = t.stats;
    final pos = _isThisTour ? tracker.lastPosition : null;
    final elapsed = st.start == null
        ? Duration.zero
        : (_recording ? DateTime.now() : st.end!).difference(st.start!);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(t.displayTitle),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'health') {
                final w = await pickWorkout(context, t.created);
                if (w == null) return;
                if (_isThisTour && tracker.recording) await tracker.stop();
                await applyWorkout(t, w);
                if (!context.mounted) return;
                Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => TourDetailScreen(tour: t)));
              } else if (v == 'delete') {
                if (await deleteTour(context, t) && context.mounted) Navigator.of(context).pop();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'health', child: Text('Training aus Samsung Health übernehmen')),
              PopupMenuItem(value: 'delete', child: Text('Tour löschen')),
            ],
          ),
          IconButton(
            tooltip: _follow ? 'Karte frei bewegen' : 'Standort folgen',
            icon: Icon(_follow ? Icons.my_location : Icons.location_searching),
            onPressed: () => setState(() => _follow = !_follow),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: TourMap(
              points: t.points,
              photos: t.photos,
              current: pos == null ? null : LatLng(pos.latitude, pos.longitude),
              follow: _follow,
            ),
          ),
          if (_isThisTour && tracker.lastError != null)
            Container(
              width: double.infinity,
              color: cs.errorContainer,
              padding: const EdgeInsets.all(8),
              child: Text(tracker.lastError!, style: TextStyle(color: cs.onErrorContainer)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Row(
              children: [
                _Stat('Zeit', fmtDuration(elapsed)),
                _Stat('Distanz', fmtDistance(st.distance)),
                _Stat('Aufstieg', '${st.ascent.round()} m'),
                _Stat('Höhe', pos == null ? '–' : '${pos.altitude.round()} m'),
              ],
            ),
          ),
          if (t.mapType == 'moto' || UwRadio.instance.active) const RadioBar(),
          if (_recording && pos != null)
            Text('GPS-Genauigkeit ± ${pos.accuracy.round()} m'
                '${tracker.paused ? ' · pausiert' : ''}',
                style: Theme.of(context).textTheme.bodySmall),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: _finishing
                  ? const Padding(
                      padding: EdgeInsets.all(8),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                        SizedBox(width: 12),
                        Text('Höhen werden mit swisstopo abgeglichen …'),
                      ]),
                    )
                  : Row(
                      children: [
                        if (!_recording)
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _start,
                              icon: const Icon(Icons.play_arrow),
                              label: Text(t.points.isEmpty ? 'Start' : 'Fortsetzen'),
                            ),
                          )
                        else
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: tracker.paused ? tracker.resume : tracker.pause,
                              icon: Icon(tracker.paused ? Icons.play_arrow : Icons.pause),
                              label: Text(tracker.paused ? 'Weiter' : 'Pause'),
                            ),
                          ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          iconSize: 28,
                          tooltip: 'Foto',
                          onPressed: _photo,
                          icon: const Icon(Icons.photo_camera),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: t.points.isEmpty && !_recording ? null : _finish,
                            icon: const Icon(Icons.flag),
                            label: const Text('Beenden'),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  const _Stat(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w600)),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}


/// Radio-Leiste in der Aufzeichnung: Sender, laufender Titel, Play/Stop.
class RadioBar extends StatelessWidget {
  const RadioBar({super.key});

  @override
  Widget build(BuildContext context) {
    final r = UwRadio.instance;
    final cs = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: Listenable.merge([r.playing, r.connecting, r.nowPlaying]),
      builder: (context, _) {
        final on = r.active;
        final sub = r.connecting.value
            ? 'Verbinde …'
            : r.playing.value
                ? (r.nowPlaying.value ?? 'Live')
                : 'Aus';
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(children: [
            Icon(Icons.radio, color: on ? cs.primary : cs.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(r.stationName.isEmpty ? 'Radio' : r.stationName,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
            if (r.connecting.value)
              const Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            IconButton.filledTonal(
              tooltip: on ? 'Radio aus' : 'Radio an',
              onPressed: r.toggle,
              icon: Icon(on ? Icons.stop : Icons.play_arrow),
            ),
          ]),
        );
      },
    );
  }
}
