import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../format.dart';
import '../gallery.dart';
import '../steps.dart';
import '../textgen.dart';
import '../elevation.dart';
import 'import_workouts.dart';
import '../models.dart';
import '../photos.dart';
import '../storage.dart';
import '../widgets/elevation_chart.dart';
import '../widgets/tour_map.dart';
import '../wordpress.dart';
import 'post_picker.dart';
import 'share_card.dart';
import '../tour_actions.dart';

class TourDetailScreen extends StatefulWidget {
  final Tour tour;
  /// direkt nach dem Übernehmen eines Trainings ohne Strecke: GPX-Auswahl anbieten
  final bool askGpx;
  const TourDetailScreen({super.key, required this.tour, this.askGpx = false});

  @override
  State<TourDetailScreen> createState() => _TourDetailScreenState();
}

class _TourDetailScreenState extends State<TourDetailScreen> {
  late final _title = TextEditingController(text: widget.tour.title);
  late final _text = TextEditingController(text: widget.tour.text);
  late final _subtitle = TextEditingController(text: widget.tour.subtitle);
  late final _highlight = TextEditingController(text: widget.tour.highlight);
  late final _tags = TextEditingController(text: widget.tour.tags.join(', '));
  bool _publish = false;
  int? _steps;

  @override
  void initState() {
    super.initState();
    final st = widget.tour.stats;
    if (widget.askGpx && !widget.tour.hasTrack) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _askForGpx());
    }
    if (widget.tour.importSteps != null && widget.tour.importSteps! > 0) {
      _steps = widget.tour.importSteps;
    } else if (st.start != null && st.end != null) {
      StepsService.between(st.start!, st.end!).then((v) {
        if (mounted && v != null && v > 0) setState(() => _steps = v);
      });
    }
  }

  Tour get t => widget.tour;

  Future<void> _askForGpx() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Strecke hinzufügen?'),
        content: const Text('Samsung Health gibt die GPS-Strecke nicht automatisch weiter – nur Distanz, '
            'Zeit und Kalorien.\n\nAm einfachsten: In Samsung Health beim Training ⋮ → Teilen bzw. '
            'GPX exportieren → „Unterwegs“ wählen. Die Strecke landet dann automatisch bei dieser Tour.\n\n'
            'Oder hier eine schon gespeicherte GPX-Datei wählen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Später')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('GPX wählen')),
        ],
      ),
    );
    if (ok == true && mounted) await _addGpx();
  }

  @override
  void dispose() {
    _saveFields();
    _title.dispose();
    _text.dispose();
    _subtitle.dispose();
    _highlight.dispose();
    _tags.dispose();
    super.dispose();
  }

  void _saveFields() {
    t.title = _title.text;
    t.text = _text.text;
    t.subtitle = _subtitle.text;
    t.highlight = _highlight.text;
    t.tags = _parseTags(_tags.text);
    TourStore.instance.save(t);
  }

  static List<String> _parseTags(String s) {
    final out = <String>[];
    for (final x in s.split(RegExp(r'[,;#\n]'))) {
      final v = x.trim();
      if (v.isNotEmpty && !out.any((e) => e.toLowerCase() == v.toLowerCase())) out.add(v);
    }
    return out;
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _addPhoto(bool gallery) async {
    try {
      if (gallery) {
        final st = t.stats;
        final day = st.start ?? t.created;
        final assets = await DayPhotoPicker.show(
          context,
          day,
          already: const {},
          from: st.start?.subtract(const Duration(minutes: 15)),
          to: st.end?.add(const Duration(minutes: 15)),
        );
        if (assets == null || assets.isEmpty) return;
        final n = await addGalleryPhotos(t, assets);
        if (mounted) {
          setState(() {});
          _snack('$n Fotos übernommen');
        }
        return;
      }
      final p = await addPhoto(t);
      if (p != null) setState(() {});
    } catch (e) {
      _snack('Foto fehlgeschlagen: $e');
    }
  }

  Future<void> _editPhoto(TourPhoto p) async {
    final c = TextEditingController(text: p.caption);
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(File(p.path), cacheWidth: 900),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              decoration: const InputDecoration(
                  labelText: 'Bildunterschrift', border: OutlineInputBorder()),
              maxLines: 2,
            ),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'delete'),
            child: Text('Entfernen', style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
          ),
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'cover'), child: const Text('Als Titelbild')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'save'), child: const Text('OK')),
        ],
      ),
    );
    if (action == null) return;
    setState(() {
      if (action == 'delete') {
        t.photos.remove(p);
      } else {
        p.caption = c.text;
        if (action == 'cover') {
          t.photos.remove(p);
          t.photos.insert(0, p);
        }
      }
    });
    await TourStore.instance.save(t);
  }

  Future<void> _upload() async {
    _saveFields();
    final s = await WpSettings.load();
    if (!mounted) return;
    if (!s.complete) {
      _snack('Bitte zuerst in den Einstellungen (Zahnrad) die Webseite verbinden.');
      return;
    }

    // Änderungs-Check: wurde der Beitrag in WordPress seit dem letzten Hochladen geändert?
    var dataOnly = false;
    if (t.wpPostId != null && !t.wpExisting) {
      if (t.textOnlyInWp) {
        dataOnly = true;
      } else {
        WpRaw? raw;
        try {
          raw = await WpClient(s).fetchRaw(t.wpPostId!);
        } catch (_) {
          raw = null; // Beitrag nicht erreichbar → normal weiter
        }
        if (!mounted) return;
        if (raw != null && raw.modified != t.wpModified) {
          final choice = await showDialog<String>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Beitrag wurde auf der Webseite geändert'),
              content: Text(t.wpModified == null
                  ? 'Ich weiss nicht sicher, ob du den Beitrag in WordPress bearbeitet hast. Wie soll ich vorgehen?'
                  : 'Seit dem letzten Hochladen wurde der Beitrag in WordPress bearbeitet. Wie soll ich vorgehen?'),
              actionsOverflowDirection: VerticalDirection.down,
              actionsOverflowButtonSpacing: 6,
              actions: [
                FilledButton(
                  onPressed: () => Navigator.pop(c, 'data'),
                  child: const Text('Nur Tourdaten und Fotos aktualisieren'),
                ),
                OutlinedButton(
                  onPressed: () => Navigator.pop(c, 'pull'),
                  child: const Text('Text aus WordPress in die App holen'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(c, 'overwrite'),
                  child: Text('Trotzdem überschreiben', style: TextStyle(color: Theme.of(c).colorScheme.error)),
                ),
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Abbrechen')),
              ],
            ),
          );
          if (choice == null) return;
          if (choice == 'pull') {
            setState(() {
              t.title = raw!.title;
              t.text = WpClient.contentToText(raw.content);
              t.wpModified = raw.modified;
              _title.text = t.title;
              _text.text = t.text;
            });
            await TourStore.instance.save(t);
            _snack('Text aus WordPress übernommen ✓');
            return;
          }
          dataOnly = choice == 'data';
        }
      }
    }
    if (!mounted) return;
    final status = ValueNotifier<String>('Verbindung wird aufgebaut …');
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(children: [
            const SizedBox(
                width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
            const SizedBox(width: 16),
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: status,
                builder: (_, v, __) => Text(v),
              ),
            ),
          ]),
        ),
      ),
    );
    final client = WpClient(s);
    if (t.wpExisting && t.wpPostId != null) {
      // eigener Beitrag: nur die Strecke ergänzen, Inhalt bleibt
      try {
        status.value = 'Strecke wird zum Beitrag hinzugefügt …';
        await client.attachTrack(t, t.wpPostId!);
        await TourStore.instance.save(t);
        if (!mounted) return;
        Navigator.of(context).pop();
        setState(() {});
        _snack('Strecke ergänzt – die Tour erscheint auf der Karte der Startseite ✓');
      } catch (e) {
        if (!mounted) return;
        Navigator.of(context).pop();
        _snack('Fehler: $e');
      }
      return;
    }
    try {
      final (id, link) =
          await client.publishTour(t,
              publish: _publish, steps: _steps, dataOnly: dataOnly, onStatus: (v) => status.value = v);
      t.wpPostId = id;
      t.wpLink = link;
      await TourStore.instance.save(t);
      if (!mounted) return;
      Navigator.of(context).pop();
      setState(() {});
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(_publish ? 'Veröffentlicht 🎉' : 'Entwurf gespeichert ✓'),
          content: Text(_publish
              ? 'Der Beitrag ist jetzt auf deiner Webseite.'
              : 'Der Beitrag liegt als Entwurf in WordPress. Dort kannst du ihn noch anpassen und veröffentlichen.'),
          actionsOverflowButtonSpacing: 4,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Schliessen'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(c);
                _launch(client.editLink(id));
              },
              child: const Text('In WordPress bearbeiten'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(c);
                _launch(link);
              },
              child: const Text('Ansehen'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Hochladen fehlgeschlagen'),
          content: Text('$e\n\nBereits hochgeladene Fotos werden beim nächsten Versuch nicht doppelt hochgeladen.'),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK')),
          ],
        ),
      );
    }
  }

  bool _generating = false;

  Future<void> _linkHealth() async {
    final day = t.points.isNotEmpty ? t.points.first.time : t.created;
    final w = await pickWorkout(context, day);
    if (w == null) return;
    await applyWorkout(t, w);
    if (!mounted) return;
    setState(() => _steps = t.importSteps ?? _steps);
    if (t.hasTrack) {
      _snack('Daten und GPS-Strecke aus Samsung Health übernommen');
    } else {
      await _askForGpx();
    }
  }

  Future<void> _addGpx() async {
    final r = await pickGpx(context);
    if (r == null) return;
    final (pts, _, gpxSteps) = r;
    t.points
      ..clear()
      ..addAll(pts);
    // Samsung-Health-Werte gelten fürs ganze Training (inkl. Bahn/Bus) –
    // mit GPX zählen die Werte der aufgezeichneten Strecke.
    if (gpxSteps != null) {
      t.importSteps = gpxSteps;
      _steps = gpxSteps;
    }
    try {
      await ElevationService.correct(t);
    } catch (_) {}
    await TourStore.instance.save(t);
    if (!mounted) return;
    setState(() {});
    _snack('Strecke übernommen: ${fmtDistance(t.stats.distance)} · ↑ ${t.stats.ascent.round()} m');
  }

  Future<void> _generate() async {
    if (_text.text.trim().isNotEmpty && t.text != _text.text) _saveFields();
    if (_text.text.trim().isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Texte vorschlagen?'),
          content: const Text('Der Vorschlag ersetzt den Text im Feld. Dein bisheriger Text wird unten angehängt.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Vorschlagen')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _generating = true);
    t.text = _text.text;
    final g = await TextGenerator.forTour(t, steps: _steps);
    if (!mounted) return;
    setState(() {
      _generating = false;
      _text.text = g.website;
      t.text = g.website;
      t.instagram = g.instagram;
      if (_tags.text.trim().isEmpty && g.webTags.isNotEmpty) {
        _tags.text = g.webTags.join(', ');
        t.tags = g.webTags;
      }
      if (t.title.trim().isEmpty) {
        final first = g.instagram.split('\n').first.replaceAll(RegExp(r'[^\p{L}\p{N}\s–-]', unicode: true), '').trim();
        if (first.isNotEmpty) {
          t.title = first;
          _title.text = first;
        }
      }
    });
    TourStore.instance.save(t);
    _snack('Text vorgeschlagen ✓ – Instagram-Text gibt es über den Knopf „Instagram-Text“');
  }

  Future<void> _showInstagram() async {
    final c = TextEditingController(text: t.instagram);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Text für Instagram', style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Kurz, mit höchstens 5 Hashtags', style: Theme.of(ctx).textTheme.bodySmall),
          const SizedBox(height: 12),
          TextField(
            controller: c,
            maxLines: 8,
            minLines: 4,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            onChanged: (v) => t.instagram = v,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: c.text));
                Navigator.pop(ctx);
                _snack('Instagram-Text kopiert – beim Posten einfach einfügen');
              },
              icon: const Icon(Icons.copy),
              label: const Text('Kopieren'),
            ),
          ),
        ]),
      ),
    );
    TourStore.instance.save(t);
  }

  Future<void> _launch(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      _snack('Konnte den Link nicht öffnen: $url');
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = t.stats;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(t.displayTitle), actions: [
        PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'health') {
              _linkHealth();
            } else if (v == 'gpx') {
              _addGpx();
            } else if (v == 'link') {
              final p = await PostPicker.show(context, t.stats.start ?? t.created, hint: t.displayTitle);
              if (p == null || !mounted) return;
              setState(() {
                t.wpPostId = p.id;
                t.wpLink = p.link;
                t.wpStatus = p.status;
                t.wpExisting = true;
              });
              await TourStore.instance.save(t);
              _snack('Verknüpft mit „${p.title}“ – tippe auf „Strecke im Beitrag aktualisieren“.');
            } else if (v == 'delete') {
              if (await deleteTour(context, t) && mounted) Navigator.of(context).pop();
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'health', child: Text('Samsung-Health-Training übernehmen')),
            PopupMenuItem(value: 'gpx', child: Text(t.hasTrack ? 'Strecke durch GPX ersetzen' : 'GPX-Datei hinzufügen')),
            PopupMenuItem(
                value: 'link',
                child: Text(t.wpExisting ? 'Anderen Beitrag verknüpfen' : 'Mit bestehendem Beitrag verknüpfen')),
            const PopupMenuItem(value: 'delete', child: Text('Tour löschen')),
          ],
        ),
        IconButton(
          tooltip: 'Als Story teilen',
          icon: const Icon(Icons.ios_share),
          onPressed: () {
            _saveFields();
            if (t.instagram.isNotEmpty) {
              Clipboard.setData(ClipboardData(text: t.instagram));
              _snack('Instagram-Text ist kopiert – beim Posten einfügen');
            }
            final st = t.stats;
            Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ShareCardScreen(
                title: t.displayTitle,
                subtitle: fmtDate(t.created),
                facts: [
                  '🥾 ${fmtDistance(st.distance)}',
                  '↑ ${st.ascent.round()} m',
                  '⏱ ${fmtHours(st.moving)}',
                  if (t.difficulty.isNotEmpty) t.difficulty,
                  if (_steps != null && _steps! > 0) '👣 $_steps',
                ],
                photos: t.photos.map((p) => File(p.path)).toList(),
                text: t.instagram.isNotEmpty
                    ? t.instagram.split('\n').where((l) => !l.trim().startsWith('#')).join('\n').trim()
                    : '',
                suggestText: () async {
                  final g = await TextGenerator.forTour(t, steps: _steps);
                  return g.instagram.split('\n').where((l) => !l.trim().startsWith('#')).join('\n').trim();
                },
              ),
            ));
          },
        ),
      ]),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (t.hasTrack)
            SizedBox(
              height: 260,
              child: TourMap(points: t.points, photos: t.photos, onPhotoTap: _editPhoto),
            )
          else
            Card(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.source.isNotEmpty ? 'Aus ${t.source} übernommen' : 'Keine GPS-Strecke',
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 4),
                  const Text('Die Strecke fehlt noch – Samsung Health gibt sie nicht an andere Apps weiter. '
                      'Lade die GPX-Datei (Samsung Health, Relive, Komoot, Strava), dann gibt es Karte und Höhenprofil.'),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _addGpx,
                    icon: const Icon(Icons.route_outlined),
                    label: const Text('GPX-Datei hinzufügen'),
                  ),
                ]),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _chip(Icons.straighten, fmtDistance(st.distance)),
                    if (t.hasTrack) _chip(Icons.north_east, '${st.ascent.round()} m'),
                    if (t.hasTrack) _chip(Icons.south_east, '${st.descent.round()} m'),
                    if (t.importCalories != null && t.importCalories! > 0)
                      _chip(Icons.local_fire_department_outlined, '${t.importCalories} kcal'),
                    _chip(Icons.schedule, fmtHours(st.moving), tip: 'Gehzeit'),
                    if (fmtHours(st.duration) != fmtHours(st.moving))
                      _chip(Icons.timer_outlined, fmtHours(st.duration), tip: 'Gesamtzeit'),
                    if (_steps != null && _steps! > 0) _chip(Icons.directions_walk, '$_steps Schritte'),
                    if (t.hasTrack) _chip(Icons.landscape, '${fmtMeters(st.minEle)} – ${fmtMeters(st.maxEle)}'),
                  ],
                ),
                if (t.importId == null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _linkHealth,
                    icon: const Icon(Icons.favorite_outline),
                    label: const Text('Daten aus Samsung Health übernehmen'),
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Kalorien und Schritte aus Samsung Health', style: tt.bodySmall),
                  ),
                const SizedBox(height: 4),
                if (t.hasTrack) Text(
                  t.elevationCorrected
                      ? 'Höhen aus dem swisstopo-Höhenmodell'
                      : 'Höhen vom GPS (ungenauer)',
                  style: tt.bodySmall,
                ),
                const SizedBox(height: 12),
                ElevationChart(points: t.points),
                const SizedBox(height: 20),
                TextField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Titel',
                    hintText: t.displayTitle,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() => t.title = _title.text),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _subtitle,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Untertitel (optional)',
                    hintText: 'z. B. Alpweiden, Fels und ein Gipfelkreuz',
                    helperText: 'Orange Zeile unter der Überschrift – leer = automatisch',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _highlight,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Highlight (optional)',
                    hintText: 'z. B. Gipfelkreuz',
                    helperText: 'Erscheint in der schwarzen Info-Leiste',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (!t.wpExisting) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _tags,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Tags',
                      hintText: 'z. B. Klewenalp, Wandern, Schweiz',
                      helperText: 'Mit Komma trennen – „Texte vorschlagen“ füllt sie automatisch',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => t.tags = _parseTags(v),
                  ),
                ],
                const SizedBox(height: 12),
                Text('ART (FÜR DIE KARTE AUF DER STARTSEITE)', style: tt.labelSmall),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'hike', label: Text('🥾 Wandern')),
                    ButtonSegment(value: 'moto', label: Text('🏍️ Motorrad')),
                    ButtonSegment(value: 'trip', label: Text('🌴 Urlaub')),
                  ],
                  selected: {t.mapType},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) {
                    setState(() => t.mapType = v.first);
                    TourStore.instance.save(t);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: t.difficulty,
                  decoration: const InputDecoration(
                      labelText: 'Schwierigkeit (SAC)', border: OutlineInputBorder()),
                  items: [
                    for (final e in difficulties.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) {
                    t.difficulty = v ?? '';
                    TourStore.instance.save(t);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _text,
                  minLines: 5,
                  maxLines: 15,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Text zum Beitrag',
                    hintText: 'Wie war die Tour? Route, Highlights, Einkehr …',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  OutlinedButton.icon(
                    onPressed: _generating ? null : _generate,
                    icon: _generating
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.auto_awesome),
                    label: const Text('Texte vorschlagen'),
                  ),
                  if (t.instagram.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: _showInstagram,
                      icon: const Icon(Icons.tag),
                      label: const Text('Instagram-Text'),
                    ),
                ]),
                const SizedBox(height: 20),
                Row(children: [
                  Text('Fotos (${t.photos.length})', style: tt.titleMedium),
                  const Spacer(),
                  IconButton(
                      tooltip: 'Aus Galerie',
                      onPressed: () => _addPhoto(true),
                      icon: const Icon(Icons.photo_library_outlined)),
                  IconButton(
                      tooltip: 'Foto aufnehmen',
                      onPressed: () => _addPhoto(false),
                      icon: const Icon(Icons.photo_camera_outlined)),
                ]),
                if (t.photos.isEmpty)
                  Text('Noch keine Fotos.', style: tt.bodySmall)
                else
                  SizedBox(
                    height: 96,
                    // gedrückt halten und ziehen = Reihenfolge ändern (auch auf der Webseite)
                    child: ReorderableListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: t.photos.length,
                      proxyDecorator: (child, _, __) => Material(color: Colors.transparent, elevation: 6, child: child),
                      onReorder: (from, to) {
                        setState(() {
                          if (to > from) to--;
                          final p = t.photos.removeAt(from);
                          t.photos.insert(to, p);
                        });
                        TourStore.instance.save(t);
                      },
                      itemBuilder: (_, i) {
                        final p = t.photos[i];
                        return Padding(
                          key: ValueKey(p.path),
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () => _editPhoto(p),
                            child: Stack(children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.file(File(p.path),
                                    width: 96, height: 96, fit: BoxFit.cover, cacheWidth: 240),
                              ),
                              if (i == 0)
                                const Positioned(
                                    left: 4,
                                    top: 4,
                                    child: Icon(Icons.star, color: Colors.amber, size: 18)),
                              if (p.caption.isNotEmpty)
                                const Positioned(
                                    right: 4,
                                    bottom: 4,
                                    child: Icon(Icons.notes, color: Colors.white, size: 18)),
                            ]),
                          ),
                        );
                      },
                    ),
                  ),
                if (t.photos.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Gedrückt halten und ziehen zum Sortieren – ⭐ erstes Foto = Beitragsbild',
                        style: tt.bodySmall),
                  ),
                const SizedBox(height: 20),
                if (!t.isShared && t.wpSuggestId != null)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.manage_search),
                      title: Text('Passender Beitrag: ${t.wpSuggestTitle ?? ''}'),
                      subtitle: const Text('Verknüpfen ergänzt dort nur die Strecke.'),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'Verwerfen',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            setState(() {
                              t.wpSuggestId = null;
                              t.wpSuggestTitle = null;
                            });
                            TourStore.instance.save(t);
                          },
                        ),
                        IconButton(
                          tooltip: 'Verknüpfen',
                          icon: const Icon(Icons.check_circle, color: Colors.green),
                          onPressed: () async {
                            setState(() {
                              t.wpPostId = t.wpSuggestId;
                              t.wpExisting = true;
                              t.wpSuggestId = null;
                              t.wpSuggestTitle = null;
                            });
                            await TourStore.instance.save(t);
                            _upload();
                          },
                        ),
                      ]),
                    ),
                  ),
                if (t.wpExisting)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.link),
                      title: const Text('Mit deinem eigenen Beitrag verknüpft'),
                      subtitle: const Text('Text und Gestaltung bleiben, die App ergänzt nur die Strecke für die Karte.'),
                      trailing: IconButton(
                        tooltip: 'Verknüpfung lösen',
                        icon: const Icon(Icons.link_off),
                        onPressed: () {
                          setState(() {
                            t.wpExisting = false;
                            t.wpPostId = null;
                            t.wpLink = null;
                            t.wpStatus = '';
                          });
                          TourStore.instance.save(t);
                        },
                      ),
                    ),
                  ),
                if (t.isShared && !t.wpExisting)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Text nur in WordPress bearbeiten'),
                    subtitle: const Text('Beim Aktualisieren schickt die App nur noch Tourdaten und Fotos – dein Text bleibt sicher.'),
                    value: t.textOnlyInWp,
                    onChanged: (v) {
                      setState(() => t.textOnlyInWp = v);
                      TourStore.instance.save(t);
                    },
                  ),
                if (!t.wpExisting)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Direkt veröffentlichen'),
                  subtitle: const Text('Aus: wird als Entwurf gespeichert'),
                  value: _publish,
                  onChanged: (v) => setState(() => _publish = v),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _upload,
                    icon: const Icon(Icons.cloud_upload_outlined),
                    label: Text(t.wpExisting
                        ? 'Strecke im Beitrag aktualisieren'
                        : t.textOnlyInWp
                            ? 'Tourdaten und Fotos aktualisieren'
                            : t.wpPostId == null
                            ? 'Auf die Webseite hochladen'
                            : 'Beitrag aktualisieren'),
                  ),
                ),
                if (t.wpLink != null) ...[
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton.icon(
                      onPressed: () => _launch(t.wpLink!),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('Beitrag ansehen'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String text, {String? tip}) {
    final c = Chip(avatar: Icon(icon, size: 18), label: Text(text));
    return tip == null ? c : Tooltip(message: tip, child: c);
  }
}
