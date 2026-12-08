import 'package:flutter/material.dart';

import '../home_widget_sync.dart';
import '../bt.dart';
import '../radio.dart';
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
  bool _radio = false;
  String _station = 'live', _quality = 'mp3-192';
  final _url = TextEditingController();
  String? _btDev, _btName;
  String _btAction = 'radio';
  List<Map<String, String>> _bonded = [];

  @override
  void initState() {
    super.initState();
    SystemService.motoApps().then((v) {
      if (mounted) setState(() => _selected = v);
    });
    SystemService.motoPlayDelay().then((v) {
      if (mounted) setState(() => _play = v);
    });
    () async {
      final on = await UwRadio.enabled(), st = await UwRadio.station(), q = await UwRadio.quality();
      final u = await UwRadio.customUrl();
      if (!mounted) return;
      setState(() {
        _radio = on;
        _station = st;
        _quality = q;
        _url.text = u;
      });
    }();
    () async {
      final d = await BtHeadset.device(), n = await BtHeadset.deviceName(), a = await BtHeadset.action();
      final list = await BtHeadset.permission() ? await BtHeadset.bonded() : <Map<String, String>>[];
      if (!mounted) return;
      setState(() {
        _btDev = d;
        _btName = n;
        _btAction = a;
        _bonded = list;
      });
    }();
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

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Widget _radioCard() {
    final r = UwRadio.instance;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.radio),
            title: const Text('Radio in der App'),
            subtitle: const Text('Spielt den Stream direkt – ohne Radio-App, läuft auch bei gesperrtem Bildschirm'),
            value: _radio,
            onChanged: (v) {
              setState(() => _radio = v);
              UwRadio.setEnabled(v);
            },
          ),
          if (_radio) ...[
            DropdownButtonFormField<String>(
              initialValue: radioStations.any((x) => x.slug == _station) ? _station : 'live',
              decoration: const InputDecoration(labelText: 'Sender', isDense: true),
              items: [for (final st in radioStations) DropdownMenuItem(value: st.slug, child: Text(st.name))],
              onChanged: (v) {
                if (v == null) return;
                setState(() => _station = v);
                UwRadio.setStation(v);
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _quality,
              decoration: const InputDecoration(labelText: 'Qualität (mobile Daten)', isDense: true),
              items: [
                for (final e in radioQualities.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() => _quality = v);
                UwRadio.setQuality(v);
              },
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Eigene Stream-Adresse', style: TextStyle(fontSize: 14)),
              children: [
                TextField(
                  controller: _url,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                      hintText: 'https://… (leer = Sender oben)', isDense: true),
                  onChanged: UwRadio.setCustomUrl,
                ),
              ],
            ),
            AnimatedBuilder(
              animation: Listenable.merge([r.playing, r.connecting, r.nowPlaying]),
              builder: (_, __) => Row(children: [
                TextButton.icon(
                  onPressed: () async {
                    if (r.active) {
                      await r.stop();
                    } else {
                      await r.play();
                    }
                    if (mounted) setState(() {});
                  },
                  icon: Icon(r.active ? Icons.stop : Icons.play_arrow),
                  label: Text(r.active ? 'Stopp' : 'Probehören'),
                ),
                Expanded(
                  child: Text(
                    r.connecting.value ? 'Verbinde …' : (r.playing.value ? (r.nowPlaying.value ?? 'Live') : ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ]),
            ),
            if (_selected.any((a) => (a['label'] ?? a['package'] ?? '').toLowerCase().contains('sunshine') ||
                (a['package'] ?? '').contains('sunshine')))
              Text('Tipp: Die sunshine-live-App unten kannst du jetzt entfernen – sonst laufen zwei Radios.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
          ],
        ]),
      ),
    );
  }

  Future<void> _loadBonded() async {
    final ok = await BtHeadset.permission();
    if (!ok) {
      // Android fragt jetzt nach „Geräte in der Nähe“ – danach nochmals laden
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    final list = await BtHeadset.bonded();
    if (!mounted) return;
    setState(() => _bonded = list);
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Keine Geräte gefunden – bitte „Geräte in der Nähe“ erlauben und Bluetooth einschalten.')));
    }
  }

  Widget _btCard() {
    final items = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: '', child: Text('Aus')),
      for (final d in _bonded) DropdownMenuItem(value: d['address'], child: Text(d['name'] ?? '')),
      if (_btDev != null && !_bonded.any((d) => d['address'] == _btDev))
        DropdownMenuItem(value: _btDev, child: Text(_btName ?? _btDev!)),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.headset_mic),
            SizedBox(width: 10),
            Expanded(child: Text('Headset verbunden → starten', style: TextStyle(fontWeight: FontWeight.w600))),
          ]),
          const SizedBox(height: 4),
          const Text('Sobald sich dein Helm-Headset verbindet, startet das Radio bzw. die Motorrad-Tour. '
              'Ist die App geschlossen, kommt eine Benachrichtigung zum Antippen.',
              style: TextStyle(fontSize: 12)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _btDev ?? '',
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Gerät', isDense: true),
                items: items,
                onChanged: (v) {
                  final name = _bonded.where((d) => d['address'] == v).map((d) => d['name']).firstOrNull;
                  setState(() {
                    _btDev = (v == null || v.isEmpty) ? null : v;
                    _btName = name;
                  });
                  BtHeadset.setDevice(_btDev, name);
                },
              ),
            ),
            IconButton(tooltip: 'Geräte laden', onPressed: _loadBonded, icon: const Icon(Icons.refresh)),
          ]),
          if (_btDev != null) ...[
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'radio', label: Text('Radio'), icon: Icon(Icons.radio)),
                ButtonSegment(value: 'moto', label: Text('Moto-Tour'), icon: Icon(Icons.two_wheeler)),
              ],
              selected: {_btAction},
              onSelectionChanged: (v) {
                setState(() => _btAction = v.first);
                BtHeadset.setAction(v.first);
              },
            ),
          ],
        ]),
      ),
    );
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
        Flexible(
          flex: 3,
          child: SingleChildScrollView(
          child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Das startet zusammen mit einer Motorrad-Tour – über den Knopf „🏍 MOTO“ im Widget '
                'oder „Motorrad-Tour starten“ in der App. Die zuletzt gewählte App liegt danach oben.'),
            const SizedBox(height: 10),
            _radioCard(),
            _btCard(),
            const Text('Weitere Apps', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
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
                      playAfterMs: _radio ? 0 : _play * 1000),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Jetzt testen'),
                ),
              ),
            if (!_radio) SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Radio-App automatisch abspielen'),
              subtitle: Text(_play > 0
                  ? 'Drückt nach $_play Sekunden „Play“ – wie die Play-Taste am Kopfhörer'
                  : 'Aus – Play selbst drücken'),
              value: _play > 0,
              onChanged: (v) {
                setState(() => _play = v ? 4 : 0);
                SystemService.setMotoPlayDelay(_play);
              },
            ),
            if (!_radio && _play > 0)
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
          ),
        ),
        Expanded(
          flex: 2,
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
