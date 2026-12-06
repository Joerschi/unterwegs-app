import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../format.dart';
import '../models.dart';
import '../storage.dart';
import '../theme.dart';
import 'tour_detail.dart';

const _typeColor = {'hike': Color(0xFF2F9E6A), 'moto': Color(0xFFFD7906), 'trip': Color(0xFF1E88C9)};
const _typeLabel = {'hike': '🥾 Wandern', 'moto': '🏍️ Motorrad', 'trip': '🌴 Urlaub'};
const _monthShort = ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];

/// Statistik: Kilometer, Höhenmeter, Rekorde und alle Strecken auf einer Karte.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  List<Tour> _tours = [];
  bool _loading = true;
  int? _year; // null = alle Jahre
  String _type = 'all';
  bool _ascent = false; // Balken: Kilometer oder Höhenmeter

  @override
  void initState() {
    super.initState();
    TourStore.instance.loadAll().then((t) {
      if (!mounted) return;
      setState(() {
        _tours = t.where((x) => x.finished).toList();
        _loading = false;
        final years = _years;
        _year = years.contains(DateTime.now().year) ? DateTime.now().year : (years.isEmpty ? null : years.first);
      });
    });
  }

  DateTime _date(Tour t) => t.stats.start ?? t.created;

  List<int> get _years => (_tours.map((t) => _date(t).year).toSet().toList()..sort((a, b) => b.compareTo(a)));

  List<Tour> get _filtered => _tours
      .where((t) => (_year == null || _date(t).year == _year) && (_type == 'all' || t.mapType == _type))
      .toList();

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final list = _filtered;
    final stats = list.map((t) => t.stats).toList();
    final km = stats.fold<double>(0, (a, s) => a + s.distance) / 1000;
    final hm = list.fold<double>(0, (a, t) => a + (t.hasTrack ? t.stats.ascent : 0));
    final time = stats.fold<Duration>(Duration.zero, (a, s) => a + s.moving);
    final steps = list.fold<int>(0, (a, t) => a + (t.importSteps ?? 0));
    Tour? longest, highest, mostUp;
    for (final t in list) {
      final s = t.stats;
      if (longest == null || s.distance > longest.stats.distance) longest = t;
      if (t.hasTrack && (s.maxEle ?? 0) > (highest?.stats.maxEle ?? -1)) highest = t;
      if (t.hasTrack && s.ascent > (mostUp?.stats.ascent ?? -1)) mostUp = t;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('STATISTIK')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _tours.isEmpty
              ? const Center(child: Text('Noch keine Touren – die Statistik füllt sich mit jeder Tour.'))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    // Jahr
                    SizedBox(
                      height: 46,
                      child: ListView(scrollDirection: Axis.horizontal, children: [
                        _chip('Alle Jahre', _year == null, () => setState(() => _year = null)),
                        for (final y in _years) _chip('$y', _year == y, () => setState(() => _year = y)),
                      ]),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 46,
                      child: ListView(scrollDirection: Axis.horizontal, children: [
                        _chip('Alle Arten', _type == 'all', () => setState(() => _type = 'all')),
                        for (final e in _typeLabel.entries)
                          _chip(e.value, _type == e.key, () => setState(() => _type = e.key)),
                      ]),
                    ),
                    const SizedBox(height: 14),

                    // Kacheln
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 2.1,
                      children: [
                        _tile('Touren', '${list.length}'),
                        _tile('Kilometer', km >= 100 ? km.round().toString() : km.toStringAsFixed(1)),
                        _tile('Höhenmeter', _thousands(hm.round())),
                        _tile('Unterwegs', '${time.inHours} h'),
                        if (steps > 0) _tile('Schritte', _thousands(steps)),
                        _tile('Ø pro Tour', list.isEmpty ? '–' : '${(km / list.length).toStringAsFixed(1)} km'),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Balken pro Monat
                    if (_year != null) ...[
                      Row(children: [
                        Text('PRO MONAT', style: Brand.kicker()),
                        const Spacer(),
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(value: false, label: Text('km')),
                            ButtonSegment(value: true, label: Text('Hm')),
                          ],
                          selected: {_ascent},
                          showSelectedIcon: false,
                          style: const ButtonStyle(visualDensity: VisualDensity.compact),
                          onSelectionChanged: (v) => setState(() => _ascent = v.first),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      SizedBox(height: 170, child: _MonthBars(tours: list, ascent: _ascent)),
                      const SizedBox(height: 20),
                    ],

                    // Rekorde
                    Text('REKORDE', style: Brand.kicker()),
                    const SizedBox(height: 6),
                    if (longest != null)
                      _record('📏 Längste Tour', longest, fmtDistance(longest.stats.distance)),
                    if (mostUp != null && mostUp.stats.ascent > 0)
                      _record('⛰️ Meiste Höhenmeter', mostUp, '${mostUp.stats.ascent.round()} m'),
                    if (highest != null && highest.stats.maxEle != null)
                      _record('🏔️ Höchster Punkt', highest, '${highest.stats.maxEle!.round()} m ü. M.'),
                    const SizedBox(height: 20),

                    // Karte
                    Text('ALLE STRECKEN', style: Brand.kicker()),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(height: 360, child: _AllMap(tours: list, onTap: _open)),
                    ),
                    const SizedBox(height: 6),
                    Wrap(spacing: 12, children: [
                      for (final e in _typeLabel.entries)
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(width: 14, height: 4, color: _typeColor[e.key]),
                          const SizedBox(width: 4),
                          Text(e.value, style: tt.bodySmall),
                        ]),
                    ]),
                  ],
                ),
    );
  }

  void _open(Tour t) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => TourDetailScreen(tour: t)));

  static String _thousands(int v) {
    final s = v.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write("'");
      b.write(s[i]);
    }
    return b.toString();
  }

  Widget _chip(String label, bool sel, VoidCallback onTap) {
    final m = RegExp(r'^(\S+)\s(.+)$').firstMatch(label);
    final hasEmoji = m != null && !RegExp(r'^[A-Za-z0-9ÄÖÜäöü]').hasMatch(m.group(1)!);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Center(child: BrandChip(
        emoji: hasEmoji ? m.group(1)! : '',
        label: hasEmoji ? m.group(2)! : label,
        selected: sel,
        onTap: onTap,
      )),
    );
  }

  Widget _tile(String label, String value) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: const Border(left: BorderSide(color: Brand.orange, width: 3)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(label.toUpperCase(), style: Brand.kicker(size: 11)),
          const SizedBox(height: 2),
          Text(value, style: Brand.headline(26, color: Theme.of(context).colorScheme.onSurface)),
        ]),
      );

  Widget _record(String label, Tour t, String value) => Card(
        child: ListTile(
          title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${t.displayTitle} · ${fmtDate(_date(t))}'),
          trailing: Text(value, style: Brand.headline(18, color: Brand.orange)),
          onTap: () => _open(t),
        ),
      );
}

class _MonthBars extends StatelessWidget {
  final List<Tour> tours;
  final bool ascent;
  const _MonthBars({required this.tours, required this.ascent});

  @override
  Widget build(BuildContext context) {
    final values = List<double>.filled(12, 0);
    for (final t in tours) {
      final m = (t.stats.start ?? t.created).month - 1;
      values[m] += ascent ? (t.hasTrack ? t.stats.ascent : 0) : t.stats.distance / 1000;
    }
    final maxV = values.reduce(math.max);
    final color = Theme.of(context).textTheme.bodySmall?.color ?? Colors.grey;
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (var i = 0; i < 12; i++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (values[i] > 0)
                Text(values[i] >= 100 ? values[i].round().toString() : values[i].toStringAsFixed(0),
                    style: TextStyle(fontSize: 9, color: color)),
              const SizedBox(height: 2),
              AnimatedContainer(
                duration: const Duration(milliseconds: 400),
                height: maxV <= 0 ? 2 : math.max(2, values[i] / maxV * 120),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFF9A4D), Brand.orange],
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 4),
              Text(_monthShort[i], style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
    ]);
  }
}

class _AllMap extends StatelessWidget {
  final List<Tour> tours;
  final void Function(Tour) onTap;
  const _AllMap({required this.tours, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final withTrack = tours.where((t) => t.hasTrack).toList();
    final all = <LatLng>[];
    final lines = <Polyline>[];
    final markers = <Marker>[];
    for (final t in withTrack) {
      final step = math.max(1, (t.points.length / 300).ceil());
      final pts = <LatLng>[];
      for (var i = 0; i < t.points.length; i += step) {
        pts.add(LatLng(t.points[i].lat, t.points[i].lon));
      }
      all.addAll(pts);
      lines.add(Polyline(points: pts, strokeWidth: 3.5, color: _typeColor[t.mapType] ?? Brand.orange));
      markers.add(Marker(
        point: pts.first,
        width: 26,
        height: 26,
        child: GestureDetector(
          onTap: () => onTap(t),
          child: Container(
            decoration: BoxDecoration(
              color: _typeColor[t.mapType] ?? Brand.orange,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Center(
              child: Text(t.mapType == 'moto' ? '🏍' : t.mapType == 'trip' ? '🌴' : '🥾',
                  style: const TextStyle(fontSize: 11)),
            ),
          ),
        ),
      ));
    }
    if (all.isEmpty) {
      return Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: const Text('Keine Touren mit GPS-Strecke.'),
      );
    }
    return FlutterMap(
      key: ValueKey(withTrack.length),
      options: MapOptions(
        initialCenter: all.first,
        initialZoom: 8,
        initialCameraFit: all.length > 1
            ? CameraFit.bounds(bounds: LatLngBounds.fromPoints(all), padding: const EdgeInsets.all(28))
            : null,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'me.howeverto.unterwegs',
        ),
        PolylineLayer(polylines: lines),
        MarkerLayer(markers: markers),
        RichAttributionWidget(attributions: [TextSourceAttribution('© OpenStreetMap-Mitwirkende')]),
      ],
    );
  }
}
