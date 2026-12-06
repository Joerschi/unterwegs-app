import 'package:flutter/material.dart';

import '../diary.dart';
import '../gallery.dart';
import '../models.dart';
import '../storage.dart';
import 'diary_entry.dart';
import 'settings.dart';

class DiaryListScreen extends StatefulWidget {
  const DiaryListScreen({super.key});

  @override
  State<DiaryListScreen> createState() => _DiaryListScreenState();
}

class _DiaryListScreenState extends State<DiaryListScreen> {
  List<DiaryEntry> _entries = [];
  Map<String, List<Tour>> _toursByDay = {};
  bool _loading = true;
  String _query = '';
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final entries = await DiaryStore.instance.loadAll();
    final tours = await TourStore.instance.loadAll();
    final byDay = <String, List<Tour>>{};
    for (final t in tours) {
      byDay.putIfAbsent(DiaryEntry.keyFor(t.created), () => []).add(t);
    }
    // Tage mit Tour, aber ohne Eintrag trotzdem zeigen
    final have = entries.map((e) => e.day).toSet();
    for (final day in byDay.keys) {
      if (!have.contains(day)) entries.add(DiaryEntry(day: day));
    }
    entries.sort((a, b) => b.day.compareTo(a.day));
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _toursByDay = byDay;
      _loading = false;
    });
  }

  Future<void> _open(DateTime day) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DiaryEntryScreen(day: day)));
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
    if (d != null) _open(d);
  }

  @override
  Widget build(BuildContext context) {
    final today = DiaryEntry.keyFor(DateTime.now());
    final q = _query.toLowerCase();
    final list = q.isEmpty
        ? _entries
        : _entries.where((e) {
            final tours = _toursByDay[e.day] ?? [];
            return e.text.toLowerCase().contains(q) ||
                tours.any((t) => t.displayTitle.toLowerCase().contains(q));
          }).toList();
    final hasToday = _entries.any((e) => e.day == today && !e.isEmpty);

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Im Tagebuch suchen', border: InputBorder.none),
                onChanged: (v) => setState(() => _query = v),
              )
            : const Text('Tagebuch'),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              _query = '';
            }),
          ),
          IconButton(
            tooltip: 'Anderer Tag',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: _pickDay,
          ),
          IconButton(
            tooltip: 'Einstellungen',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(DateTime.now()),
        icon: Icon(hasToday ? Icons.edit : Icons.add),
        label: Text(hasToday ? 'Heute' : 'Heute schreiben'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : list.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      q.isEmpty
                          ? 'Dein Tagebuch ist noch leer.\nTippe auf „Heute schreiben“.'
                          : 'Nichts gefunden.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _reload,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final e = list[i];
                      final tours = _toursByDay[e.day] ?? [];
                      final showMonth = i == 0 || list[i - 1].day.substring(0, 7) != e.day.substring(0, 7);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (showMonth)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
                              child: Text(
                                fmtLongDate(e.date).split(', ').last.split(' ').skip(1).join(' '),
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                    color: Theme.of(context).colorScheme.primary),
                              ),
                            ),
                          _EntryCard(entry: e, tours: tours, onTap: () => _open(e.date)),
                        ],
                      );
                    },
                  ),
                ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  final DiaryEntry entry;
  final List<Tour> tours;
  final VoidCallback onTap;
  const _EntryCard({required this.entry, required this.tours, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final tt = Theme.of(context).textTheme;
    final firstPhoto = e.photos.isNotEmpty
        ? e.photos.first
        : null;
    final tourPhoto = firstPhoto == null
        ? tours.expand((t) => t.photos).cast<TourPhoto?>().firstWhere((_) => true, orElse: () => null)
        : null;
    final preview = e.text.trim().isNotEmpty
        ? e.text.trim().split('\n').first
        : tours.isNotEmpty
            ? tours.map((t) => t.displayTitle).join(', ')
            : '';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            if (firstPhoto != null || tourPhoto != null)
              SizedBox(
                width: 88,
                height: 88,
                child: PhotoThumb(
                  assetId: firstPhoto?.assetId,
                  path: firstPhoto?.path ?? tourPhoto?.path,
                  size: 88,
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(child: Text(fmtLongDate(e.date), style: tt.titleSmall)),
                      if (e.mood.isNotEmpty) Text(e.mood, style: const TextStyle(fontSize: 20)),
                    ]),
                    if (preview.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (tours.isNotEmpty) '🥾 ${tours.length == 1 ? '1 Tour' : '${tours.length} Touren'}',
                        if (e.photos.isNotEmpty) '📷 ${e.photos.length}',
                        if (e.steps != null) '👣 ${e.steps}',
                      ].join('   '),
                      style: tt.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
