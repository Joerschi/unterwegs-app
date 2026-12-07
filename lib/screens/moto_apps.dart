import 'package:flutter/material.dart';

import '../home_widget_sync.dart';
import '../system.dart';
import '../tracker.dart';

/// Moto-Start: Apps auswählen, die mit einer Motorrad-Tour gestartet werden (z. B. Radio, Blitzer).
class MotoAppsScreen extends StatefulWidget {
  const MotoAppsScreen({super.key});

  @override
  State<MotoAppsScreen> createState() => _MotoAppsScreenState();
}

class _MotoAppsScreenState extends State<MotoAppsScreen> {
  List<Map<String, String>> _selected = [];
  List<InstalledApp>? _all;
  String _q = '';
  int _play = 4;

  @override
  void initState() {
    super.initState();
    SystemService.motoApps().then((v) {
      if (mounted) setState(() => _selected = v);
    });
    SystemService.motoPlayDelay().then((v) {
      if (mounted) setState(() => _play = v);
    });
    SystemService.apps().then((v) {
      if (mounted) setState(() => _all = v);
    }).catchError((_) {
      if (mounted) setState(() => _all = []);
    });
  }

  Future<void> _save() async {
    await SystemService.saveMotoApps(_selected);
    TourWidget.update(recording: Tracker.instance.recording, tour: Tracker.instance.tour);
  }

  bool _isSel(String p) => _selected.any((a) => a['package'] == p);

  @override
  Widget build(BuildContext context) {
    final all = (_all ?? [])
        .where((a) => _q.isEmpty || a.label.toLowerCase().contains(_q.toLowerCase()))
        .toList();
    InstalledApp? find(String p) => (_all ?? []).where((a) => a.package == p).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('MOTO-START')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Diese Apps starten zusammen mit einer Motorrad-Tour – über den Knopf „🏍 MOTO“ im Widget '
                'oder „Motorrad-Tour starten“ in der App. Die zuletzt gewählte App liegt danach oben.'),
            const SizedBox(height: 10),
            if (_selected.isEmpty)
              const Text('Noch keine Apps gewählt.', style: TextStyle(fontStyle: FontStyle.italic))
            else
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                onReorder: (a, b) {
                  setState(() {
                    if (b > a) b--;
                    _selected.insert(b, _selected.removeAt(a));
                  });
                  _save();
                },
                children: [
                  for (final a in _selected)
                    ListTile(
                      key: ValueKey(a['package']),
                      contentPadding: EdgeInsets.zero,
                      leading: find(a['package']!)?.icon != null
                          ? Image.memory(find(a['package']!)!.icon!, width: 36, height: 36)
                          : const Icon(Icons.apps),
                      title: Text(a['label'] ?? a['package']!),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () {
                            setState(() => _selected.removeWhere((x) => x['package'] == a['package']));
                            _save();
                          },
                        ),
                        const Icon(Icons.drag_handle),
                      ]),
                    ),
                ],
              ),
            if (_selected.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => SystemService.launch(_selected.map((a) => a['package']!).toList(),
                      playAfterMs: _play * 1000),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Jetzt testen'),
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Radio automatisch abspielen'),
              subtitle: Text(_play > 0
                  ? 'Drückt nach $_play Sekunden „Play“ – wie die Play-Taste am Kopfhörer'
                  : 'Aus – Play selbst drücken'),
              value: _play > 0,
              onChanged: (v) {
                setState(() => _play = v ? 4 : 0);
                SystemService.setMotoPlayDelay(_play);
              },
            ),
            if (_play > 0)
              Row(children: [
                const Text('Wartezeit'),
                Expanded(
                  child: Slider(
                    value: _play.toDouble(),
                    min: 2,
                    max: 10,
                    divisions: 8,
                    label: '$_play s',
                    onChanged: (v) => setState(() => _play = v.round()),
                    onChangeEnd: (v) => SystemService.setMotoPlayDelay(v.round()),
                  ),
                ),
                Text('$_play s'),
              ]),
            const Divider(),
            TextField(
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search), hintText: 'App suchen (z. B. Radio, Blitzer)', isDense: true),
              onChanged: (v) => setState(() => _q = v),
            ),
          ]),
        ),
        Expanded(
          child: _all == null
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  itemCount: all.length,
                  itemBuilder: (_, i) {
                    final a = all[i];
                    final sel = _isSel(a.package);
                    return CheckboxListTile(
                      value: sel,
                      secondary: a.icon != null
                          ? Image.memory(a.icon!, width: 36, height: 36)
                          : const Icon(Icons.apps),
                      title: Text(a.label),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _selected.add({'package': a.package, 'label': a.label});
                          } else {
                            _selected.removeWhere((x) => x['package'] == a.package);
                          }
                        });
                        _save();
                      },
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
