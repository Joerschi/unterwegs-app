import 'package:flutter/material.dart';

import '../format.dart';
import '../models.dart';
import '../storage.dart';
import '../wordpress.dart';
import 'post_picker.dart';

/// Abgleich mit der Webseite: Touren mit bestehenden Beiträgen verknüpfen.
/// Vorschläge werden in der Tour gespeichert – nichts geht verloren, wenn man
/// die Seite verlässt.
class WebsiteMatchScreen extends StatefulWidget {
  /// Nur diese Touren (z. B. gerade importiert). Leer = alle ohne Beitrag.
  final List<String> tourIds;
  const WebsiteMatchScreen({super.key, this.tourIds = const []});

  @override
  State<WebsiteMatchScreen> createState() => _WebsiteMatchScreenState();
}

class _WebsiteMatchScreenState extends State<WebsiteMatchScreen> {
  List<Tour> _tours = [];
  bool _loading = true;
  bool _busy = false;
  int _progress = 0;
  bool _onlyOpen = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await TourStore.instance.loadAll();
    final ids = widget.tourIds.toSet();
    final list = all.where((t) => t.finished && (ids.isEmpty || ids.contains(t.id))).toList()
      ..sort((a, b) => (b.stats.start ?? b.created).compareTo(a.stats.start ?? a.created));
    if (!mounted) return;
    setState(() {
      _tours = list;
      _loading = false;
    });
    // Beim ersten Öffnen gleich suchen, wenn noch keine Vorschläge da sind
    if (list.any((t) => !t.isShared && t.wpSuggestId == null) && ids.isNotEmpty) _search();
  }

  List<Tour> get _visible => _onlyOpen ? _tours.where((t) => !t.isShared).toList() : _tours;

  Future<WpClient?> _client() async {
    final s = await WpSettings.load();
    if (!s.complete) {
      _snack('Bitte zuerst in den Einstellungen die Webseite verbinden.');
      return null;
    }
    return WpClient(s);
  }

  Future<void> _search() async {
    final c = await _client();
    if (c == null) return;
    final todo = _tours.where((t) => !t.isShared).toList();
    setState(() {
      _busy = true;
      _progress = 0;
    });
    for (final t in todo) {
      try {
        final day = t.stats.start ?? t.created;
        final posts = await c.postsAround(day, days: 2);
        var same = posts.where((p) => p.date.difference(day).inHours.abs() < 36).toList()
          ..sort((a, b) => a.date.difference(day).abs().compareTo(b.date.difference(day).abs()));
        // nichts am gleichen Tag (Beitrag später geschrieben)? → nach Ortsnamen im Titel suchen
        if (same.isEmpty) {
          final words = t.displayTitle
              .split(RegExp(r'[\s\-–,.()/]+'))
              .where((w) => w.length > 3 && !RegExp(r'^(tour|vom|gehen|wandern|wanderung|unterwegs|abendtour|morgen|mittag|abend|\d+)$', caseSensitive: false).hasMatch(w))
              .toList();
          for (final w in words.take(2)) {
            final found = (await c.searchPosts(w))
                .where((p) => p.date.difference(day).inDays.abs() < 60)
                .toList();
            if (found.isNotEmpty) {
              same = found;
              break;
            }
          }
        }
        if (same.isNotEmpty) {
          t.wpSuggestId = same.first.id;
          t.wpSuggestTitle = same.first.title;
        } else {
          t.wpSuggestId = null;
          t.wpSuggestTitle = null;
        }
        await TourStore.instance.save(t);
      } catch (_) {}
      if (!mounted) return;
      setState(() => _progress++);
    }
    setState(() => _busy = false);
    final n = todo.where((t) => t.wpSuggestId != null).length;
    _snack('$n passende Beiträge gefunden – bitte prüfen und verknüpfen.');
  }

  Future<bool> _link(Tour t, {WpClient? client}) async {
    final c = client ?? await _client();
    if (c == null || t.wpSuggestId == null) return false;
    try {
      await c.attachTrack(t, t.wpSuggestId!);
      t.wpSuggestId = null;
      t.wpSuggestTitle = null;
      await TourStore.instance.save(t);
      return true;
    } catch (e) {
      _snack('Fehler bei „${t.displayTitle}“: $e');
      return false;
    }
  }

  Future<void> _linkAll() async {
    final c = await _client();
    if (c == null) return;
    final todo = _tours.where((t) => !t.isShared && t.wpSuggestId != null).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${todo.length} Touren verknüpfen?'),
        content: const Text('Bei diesen Beiträgen wird nur die Strecke ergänzt. Text, Bilder und Gestaltung bleiben unverändert.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Verknüpfen')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      _busy = true;
      _progress = 0;
    });
    var n = 0;
    for (final t in todo) {
      if (await _link(t, client: c)) n++;
      if (!mounted) return;
      setState(() => _progress++);
    }
    setState(() => _busy = false);
    _snack('$n Beiträge um die Strecke ergänzt ✓');
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final list = _visible;
    final open = _tours.where((t) => !t.isShared && t.wpSuggestId != null).length;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('MIT WEBSEITE ABGLEICHEN')),
      bottomNavigationBar: open == 0
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: _busy ? null : _linkAll,
                  icon: const Icon(Icons.link),
                  label: Text('Alle $open Vorschläge verknüpfen'),
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Die App sucht Beiträge vom selben Tag. Verknüpfen ergänzt dort nur die Strecke – '
                      'die Tour erscheint dann auf der Karte der Startseite. Vorschläge bleiben gespeichert.',
                      style: tt.bodySmall),
                  const SizedBox(height: 8),
                  Row(children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _search,
                      icon: const Icon(Icons.manage_search),
                      label: const Text('Beiträge suchen'),
                    ),
                    const Spacer(),
                    FilterChip(
                      label: const Text('Nur offene'),
                      selected: _onlyOpen,
                      onSelected: (v) => setState(() => _onlyOpen = v),
                    ),
                  ]),
                  if (_busy) ...[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: _tours.isEmpty ? null : _progress / _tours.length),
                  ],
                ]),
              ),
              const Divider(height: 1),
              Expanded(
                child: list.isEmpty
                    ? const Center(child: Text('Keine offenen Touren – alles abgeglichen 👍'))
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final t = list[i];
                          final st = t.stats;
                          final type = t.mapType == 'moto' ? '🏍️' : t.mapType == 'trip' ? '🌴' : '🥾';
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('$type  ${t.displayTitle}', style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text('${fmtDate(st.start ?? t.created)} · ${fmtDistance(st.distance)}', style: tt.bodySmall),
                              const SizedBox(height: 6),
                              if (t.isShared)
                                Text(t.wpExisting ? '🔗 verknüpft' : '🌐 eigener App-Beitrag', style: tt.bodySmall)
                              else
                                Row(children: [
                                  Expanded(
                                    child: Text(
                                      t.wpSuggestId != null ? '🔍 ${t.wpSuggestTitle}' : 'Kein Beitrag gefunden',
                                      style: TextStyle(
                                          fontSize: 13,
                                          color: t.wpSuggestId != null ? null : tt.bodySmall?.color),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      final p = await PostPicker.show(context, st.start ?? t.created, hint: t.displayTitle);
                                      if (p == null) return;
                                      setState(() {
                                        t.wpSuggestId = p.id;
                                        t.wpSuggestTitle = p.title;
                                      });
                                      TourStore.instance.save(t);
                                    },
                                    child: Text(t.wpSuggestId == null ? 'Wählen' : 'Ändern'),
                                  ),
                                  if (t.wpSuggestId != null) ...[
                                    IconButton(
                                      tooltip: 'Verwerfen',
                                      icon: const Icon(Icons.close, size: 18),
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
                                      onPressed: _busy
                                          ? null
                                          : () async {
                                              if (await _link(t)) setState(() {});
                                            },
                                    ),
                                  ],
                                ]),
                            ]),
                          );
                        },
                      ),
              ),
            ]),
    );
  }
}
