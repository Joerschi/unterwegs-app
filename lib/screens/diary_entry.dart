import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:photo_manager/photo_manager.dart' as pm;

import '../diary.dart';
import '../format.dart';
import '../gallery.dart';
import '../models.dart';
import '../photos.dart';
import '../steps.dart';
import '../storage.dart';
import '../textgen.dart';
import '../theme.dart';
import 'share_card.dart';
import 'tour_detail.dart';
import 'tracking.dart';

class DiaryEntryScreen extends StatefulWidget {
  final DateTime day;
  const DiaryEntryScreen({super.key, required this.day});

  @override
  State<DiaryEntryScreen> createState() => _DiaryEntryScreenState();
}

class _DiaryEntryScreenState extends State<DiaryEntryScreen> {
  DiaryEntry? _e;
  List<Tour> _tours = [];
  final _text = TextEditingController();
  Timer? _debounce;
  bool _stepsLoading = false;
  String? _stepsError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _save();
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final e = await DiaryStore.instance.load(widget.day);
    final key = DiaryEntry.keyFor(widget.day);
    final tours = (await TourStore.instance.loadAll())
        .where((t) => DiaryEntry.keyFor(t.created) == key)
        .toList();
    if (!mounted) return;
    _text.text = e.text;
    setState(() {
      _e = e;
      _tours = tours;
    });
    _loadSteps(ask: false);
    _copyLinkedPhotos();
  }

  /// Ältere Einträge haben Galerie-Fotos nur verknüpft – jetzt als Kopie (max. 2500 px)
  /// in die App holen, damit Verschieben/Löschen in der Galerie nichts mehr ausmacht.
  Future<void> _copyLinkedPhotos() async {
    final e = _e;
    if (e == null) return;
    var changed = false;
    for (final p in e.photos.where((p) => p.path == null && p.assetId != null)) {
      final a = await pm.AssetEntity.fromId(p.assetId!);
      if (a == null) continue;
      final path = await importAssetScaled(a, 'diary_${e.day}');
      if (path != null) {
        p.path = path;
        changed = true;
      }
    }
    if (changed) {
      _save();
      if (mounted) setState(() {});
    }
  }

  Future<void> _loadSteps({required bool ask}) async {
    final e = _e;
    if (e == null) return;
    setState(() {
      _stepsLoading = true;
      _stepsError = null;
    });
    if (ask) _stepsError = await StepsService.ensureAccess(ask: true);
    final s = await StepsService.forDay(widget.day);
    if (!mounted) return;
    setState(() {
      _stepsLoading = false;
      if (s != null) {
        e.steps = s;
        _save();
      } else if (!ask) {
        _stepsError ??= 'tap';
      }
    });
  }

  void _save() {
    final e = _e;
    if (e == null) return;
    e.text = _text.text;
    DiaryStore.instance.save(e);
  }

  void _changed() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 1), _save);
  }

  Future<void> _addFromGallery() async {
    final e = _e!;
    final already = e.photos.map((p) => p.assetId).whereType<String>().toSet();
    final picked = await DayPhotoPicker.show(context, widget.day, already: already);
    if (picked == null || picked.isEmpty) return;
    for (final a in picked) {
      // Kopie (max. 2500 px) in der App – assetId bleibt, damit es nicht doppelt gewählt wird
      final path = await importAssetScaled(a, 'diary_${e.day}');
      e.photos.add(DiaryPhoto(assetId: a.id, path: path));
    }
    if (mounted) setState(() {});
    _save();
  }

  Future<void> _addFromCamera() async {
    final x = await ImagePicker().pickImage(
        source: ImageSource.camera, maxWidth: 2500, maxHeight: 2500, imageQuality: 88);
    if (x == null) return;
    final path = await TourStore.instance.importPhoto(x.path, 'diary_${_e!.day}');
    setState(() => _e!.photos.add(DiaryPhoto(path: path)));
    _save();
  }

  Future<void> _photoMenu(DiaryPhoto p) async {
    final c = TextEditingController(text: p.caption);
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: PhotoThumb(assetId: p.assetId, path: p.path, size: 280, fit: BoxFit.contain),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Notiz zum Foto', border: OutlineInputBorder()),
            ),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'remove'),
            child: Text('Entfernen', style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
          ),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'ok'), child: const Text('OK')),
        ],
      ),
    );
    if (action == null) return;
    setState(() {
      if (action == 'remove') {
        _e!.photos.remove(p);
      } else {
        p.caption = c.text;
      }
    });
    _save();
  }

  Future<void> _share() async {
    final e = _e!;
    _save();
    final files = <File>[];
    for (final p in e.photos.take(10)) {
      if (p.path != null) {
        files.add(File(p.path!));
      } else if (p.assetId != null) {
        final f = await Gallery.file(p.assetId!);
        if (f != null) files.add(f);
      }
    }
    for (final t in _tours) {
      files.addAll(t.photos.map((p) => File(p.path)));
    }
    final facts = <String>[
      for (final t in _tours) ...[
        '${t.mapType == 'moto' ? '🏍' : '🥾'} ${fmtDistance(t.stats.distance)}',
        '↑ ${t.stats.ascent.round()} m',
      ],
      if (e.steps != null && e.steps! > 0) '👣 ${e.steps} Schritte',
    ];
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ShareCardScreen(
        title: _tours.isNotEmpty ? _tours.first.displayTitle : '',
        subtitle: fmtLongDate(e.date),
        facts: facts,
        photos: files,
        text: e.text,
        sticker: e.mood,
        suggestText: _suggestText,
      ),
    ));
  }

  /// Kurzer Textvorschlag für den Tag (aus Touren, Stimmung, Schritten, Foto-Notizen)
  Future<String> _suggestText() async {
    final e = _e!;
    if (_tours.isNotEmpty) {
      final g = await TextGenerator.forTour(_tours.first, steps: e.steps);
      // Instagram-Text ohne Hashtags
      return g.instagram.split('\n').where((l) => !l.trim().startsWith('#')).join('\n').trim();
    }
    final mood = Stickers.labels[e.mood];
    final caps = e.photos.map((p) => p.caption.trim()).where((c) => c.isNotEmpty).take(3).toList();
    final parts = <String>[
      switch (e.mood) {
        'mood_mega' => 'Was für ein Tag! 🤩',
        'mood_zwinker' => 'Ein Tag mit Augenzwinkern 😉',
        'mood_passt' => 'Passt – ein richtig guter Tag.',
        'mood_muede' => 'Müde, aber zufrieden.',
        'mood_mies' => 'Nicht jeder Tag ist ein Gipfel – auch das gehört dazu.',
        _ => mood != null ? '$mood!' : 'Ein Tag, den ich festhalten möchte.',
      },
      if (caps.isNotEmpty) caps.join(' · '),
      if (e.steps != null && e.steps! > 8000) '${e.steps} Schritte – die Beine wissen, was sie getan haben.',
    ];
    return parts.join('\n');
  }

  Future<void> _changeDate() async {
    final e = _e!;
    final d = await showDatePicker(
      context: context,
      initialDate: e.date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: 'Eintrag verschieben auf',
    );
    if (d == null || DiaryEntry.keyFor(d) == e.day) return;
    _save();
    _debounce?.cancel();
    await DiaryStore.instance.move(e, d);
    _e = null; // alter Tag darf beim Schliessen nicht wieder gespeichert werden
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DiaryEntryScreen(day: d)));
  }

  Future<void> _delete() async {
    final e = _e!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Eintrag löschen?'),
        content: Text('Text, Stimmung und Fotos vom ${fmtLongDate(e.date)} werden aus dem Tagebuch entfernt. '
            'Touren an diesem Tag bleiben erhalten, die Fotos in deiner Galerie auch.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Löschen')),
        ],
      ),
    );
    if (ok != true) return;
    _debounce?.cancel();
    await DiaryStore.instance.delete(e);
    _e = null; // nicht beim Schliessen wieder speichern
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final e = _e;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(fmtLongDate(widget.day)),
        actions: [
          if (e != null)
            IconButton(
              tooltip: 'Als Story teilen',
              icon: const Icon(Icons.ios_share),
              onPressed: _share,
            ),
          if (e != null)
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'date') _changeDate();
                if (v == 'delete') _delete();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'date', child: ListTile(leading: Icon(Icons.event), title: Text('Datum ändern'))),
                PopupMenuItem(
                    value: 'delete', child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Eintrag löschen'))),
              ],
            ),
        ],
      ),
      body: e == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                // Stimmung (eigene Sticker)
                Text('WIE WAR DEIN TAG?', style: Brand.kicker()),
                const SizedBox(height: 6),
                SizedBox(
                  height: 82,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: Stickers.all.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, i) {
                      final m = Stickers.all[i];
                      final sel = e.mood == m;
                      return GestureDetector(
                        onTap: () {
                          setState(() => e.mood = sel ? '' : m);
                          _save();
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: sel ? Brand.orange : Colors.transparent, width: 3),
                          ),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            AnimatedScale(
                              scale: sel ? 1.0 : 0.85,
                              duration: const Duration(milliseconds: 150),
                              child: Sticker(m, size: 54),
                            ),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
                if (e.mood.isNotEmpty && Stickers.labels[e.mood] != null)
                  Text(Stickers.labels[e.mood]!.toUpperCase(), style: Brand.kicker(size: 11)),
                const SizedBox(height: 12),
                TextField(
                  controller: _text,
                  minLines: 8,
                  maxLines: null,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => _changed(),
                  decoration: const InputDecoration(
                    hintText: 'Was hast du heute erlebt?',
                    border: OutlineInputBorder(),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () async {
                      final t = await _suggestText();
                      if (!mounted) return;
                      setState(() => _text.text = _text.text.trim().isEmpty ? t : '${_text.text.trim()}\n\n$t');
                      _save();
                    },
                    icon: const Icon(Icons.auto_awesome, size: 18),
                    label: const Text('Text vorschlagen'),
                  ),
                ),
                const SizedBox(height: 16),

                // Schritte
                Card(
                  child: ListTile(
                    leading: const Text('👣', style: TextStyle(fontSize: 26)),
                    title: Text(e.steps != null ? '${e.steps} Schritte' : 'Schritte'),
                    subtitle: Text(_stepsLoading
                        ? 'wird geladen …'
                        : e.steps != null
                            ? 'aus Samsung Health (Health Connect)'
                            : _stepsError == null || _stepsError == 'tap'
                                ? 'Antippen, um Samsung Health zu verbinden'
                                : _stepsError!),
                    trailing: const Icon(Icons.refresh),
                    onTap: () => _loadSteps(ask: true),
                  ),
                ),
                const SizedBox(height: 16),

                // Fotos
                Row(children: [
                  Text('FOTOS', style: tt.titleMedium),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: _addFromGallery,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Fotos des Tages'),
                  ),
                  IconButton(
                    tooltip: 'Foto aufnehmen',
                    onPressed: _addFromCamera,
                    icon: const Icon(Icons.photo_camera_outlined),
                  ),
                ]),
                if (e.photos.isEmpty)
                  Text('Noch keine Fotos.', style: tt.bodySmall)
                else
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    children: [
                      for (final p in e.photos)
                        GestureDetector(
                          onTap: () => _photoMenu(p),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Stack(fit: StackFit.expand, children: [
                              PhotoThumb(assetId: p.assetId, path: p.path, size: 130),
                              if (p.caption.isNotEmpty)
                                const Positioned(
                                    right: 4, bottom: 4, child: Icon(Icons.notes, color: Colors.white, size: 18)),
                            ]),
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 16),

                // Touren
                Text('TOUREN', style: tt.titleMedium),
                const SizedBox(height: 4),
                if (_tours.isEmpty)
                  Text('Keine Tour an diesem Tag.', style: tt.bodySmall),
                for (final t in _tours)
                  Card(
                    color: cs.secondaryContainer,
                    child: ListTile(
                      leading: const Icon(Icons.terrain),
                      title: Text(t.displayTitle),
                      subtitle: Text('${fmtDistance(t.stats.distance)} · ↑ ${t.stats.ascent.round()} m'
                          ' · ${fmtHours(t.stats.moving)}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) =>
                                t.finished ? TourDetailScreen(tour: t) : TrackingScreen(tour: t)));
                        _load();
                      },
                    ),
                  ),
                const SizedBox(height: 24),
                Row(children: [
                  Icon(Icons.lock_outline, size: 16, color: tt.bodySmall?.color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Dein Tagebuch bleibt auf dem Handy und wird nicht hochgeladen.',
                        style: tt.bodySmall),
                  ),
                ]),
              ],
            ),
    );
  }
}
