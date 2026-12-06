import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../elevation.dart';
import '../format.dart';
import '../gpx.dart';
import '../models.dart';
import '../storage.dart';
import 'website_match.dart';

enum _State { waiting, working, added, duplicate, failed }

class _Item {
  final String name;
  final String path;
  _State state = _State.waiting;
  Tour? tour;
  String note = '';
  _Item(this.name, this.path);
}

/// Massenimport vieler GPX-Dateien (z. B. 60 Touren aus Relive) mit Abgleich
/// gegen bestehende Touren in der App und Beiträge auf der Webseite.
class MassImportScreen extends StatefulWidget {
  const MassImportScreen({super.key});

  @override
  State<MassImportScreen> createState() => _MassImportScreenState();
}

class _MassImportScreenState extends State<MassImportScreen> {
  final List<_Item> _items = [];
  bool _running = false;
  bool _correctHeights = true;
  String _type = 'auto';
  int _done = 0;

  Future<void> _pick() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.any, allowMultiple: true);
    if (res == null) return;
    setState(() {
      for (final f in res.files) {
        if (f.path == null) continue;
        if (_items.any((i) => i.path == f.path)) continue;
        _items.add(_Item(f.name, f.path!));
      }
    });
  }

  Future<void> _run() async {
    setState(() {
      _running = true;
      _done = 0;
    });
    final existing = await TourStore.instance.loadAll();
    // vorhandene Touren über die Startzeit erkennen (± 3 Minuten)
    final starts = existing
        .map((t) => (t.stats.start ?? t.created).millisecondsSinceEpoch)
        .toList();
    bool isDup(DateTime d) => starts.any((s) => (s - d.millisecondsSinceEpoch).abs() < 3 * 60 * 1000);

    for (final it in _items.where((i) => i.state == _State.waiting)) {
      setState(() => it.state = _State.working);
      try {
        final xml = await File(it.path).readAsString();
        final pts = Gpx.parse(xml);
        if (pts.length < 2) throw const FormatException('keine Trackpunkte');
        if (isDup(pts.first.time)) {
          it.state = _State.duplicate;
          it.note = 'schon in der App';
        } else {
          final t = Tour(
            id: 'gpx_${pts.first.time.millisecondsSinceEpoch}',
            created: pts.first.time,
            title: _cleanName(Gpx.name(xml) ?? it.name),
            points: pts,
            finished: true,
            source: 'Relive/GPX',
            importSteps: Gpx.steps(xml),
            mapType: _type == 'auto' ? Tour.guessType(pts) : _type,
          );
          if (_correctHeights) {
            try {
              await ElevationService.correct(t);
            } catch (_) {}
          }
          await TourStore.instance.save(t);
          starts.add(pts.first.time.millisecondsSinceEpoch);
          it.tour = t;
          it.state = _State.added;
          final st = t.stats;
          it.note = '${fmtDate(t.created)} · ${fmtDistance(st.distance)} · ↑ ${st.ascent.round()} m · '
              '${t.mapType == 'moto' ? '🏍️' : t.mapType == 'trip' ? '🌴' : '🥾'}';
        }
      } catch (e) {
        it.state = _State.failed;
        it.note = '$e';
      }
      if (!mounted) return;
      setState(() => _done++);
    }
    setState(() => _running = false);
  }

  static String _cleanName(String n) {
    var s = n.replaceAll(RegExp(r'\.gpx$', caseSensitive: false), '').replaceAll('_', ' ').trim();
    // reine Datums-/Nummernnamen nicht als Titel verwenden
    if (RegExp(r'^[\d\s\-:.T]+$').hasMatch(s)) return '';
    return s;
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final added = _items.where((i) => i.state == _State.added).length;
    final dup = _items.where((i) => i.state == _State.duplicate).length;
    final failed = _items.where((i) => i.state == _State.failed).length;
    final waiting = _items.where((i) => i.state == _State.waiting).length;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('GPX-MASSENIMPORT')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Viele GPX-Dateien auf einmal einlesen, z. B. deinen Relive-Export. '
                'Touren, die schon in der App sind, werden übersprungen.', style: tt.bodySmall),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in const {'auto': '✨ Art automatisch', 'hike': '🥾 Wandern', 'moto': '🏍️ Motorrad', 'trip': '🌴 Urlaub'}.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _type == e.key,
                  onSelected: _running ? null : (_) => setState(() => _type = e.key),
                ),
            ]),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Höhen mit swisstopo korrigieren'),
              subtitle: const Text('genauer, dauert pro Tour ein paar Sekunden'),
              value: _correctHeights,
              onChanged: _running ? null : (v) => setState(() => _correctHeights = v),
            ),
            Row(children: [
              OutlinedButton.icon(
                onPressed: _running ? null : _pick,
                icon: const Icon(Icons.folder_open),
                label: Text(_items.isEmpty ? 'Dateien wählen' : 'Weitere Dateien'),
              ),
              const SizedBox(width: 8),
              if (waiting > 0)
                FilledButton.icon(
                  onPressed: _running ? null : _run,
                  icon: const Icon(Icons.download),
                  label: Text('$waiting importieren'),
                ),
            ]),
            if (_running || _done > 0) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(value: _items.isEmpty ? 0 : _done / _items.length),
              const SizedBox(height: 4),
              Text('$added neu · $dup schon vorhanden · $failed Fehler', style: tt.bodySmall),
            ],
            if (!_running && added > 0) ...[
              const Divider(height: 24),
              Text('MIT DER WEBSEITE ABGLEICHEN', style: tt.labelMedium),
              const SizedBox(height: 4),
              Text('Gibt es zu den neuen Touren schon Beiträge? Die Vorschläge werden gespeichert – '
                  'du kannst den Abgleich auch später über das Menü im Tagebuch machen.',
                  style: tt.bodySmall),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => WebsiteMatchScreen(
                    tourIds: _items.where((i) => i.tour != null).map((i) => i.tour!.id).toList(),
                  ),
                )),
                icon: const Icon(Icons.manage_search),
                label: Text('$added Touren abgleichen'),
              ),
            ],
          ]),
        ),
        const SizedBox(height: 8),
        const Divider(height: 1),
        Expanded(
          child: _items.isEmpty
              ? const Center(child: Text('Noch keine Dateien gewählt.'))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: _items.length,
                  itemBuilder: (_, i) {
                    final it = _items[i];
                    final icon = switch (it.state) {
                      _State.waiting => const Icon(Icons.schedule, color: Colors.grey),
                      _State.working => const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
                      _State.added => const Icon(Icons.check_circle, color: Colors.green),
                      _State.duplicate => const Icon(Icons.copy_all, color: Colors.orange),
                      _State.failed => const Icon(Icons.error_outline, color: Colors.red),
                    };
                    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ListTile(
                        dense: true,
                        leading: icon,
                        title: Text(it.tour?.displayTitle ?? it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(it.note.isEmpty ? it.name : it.note),
                      ),
                    ]);
                  },
                ),
        ),
      ]),
    );
  }
}
