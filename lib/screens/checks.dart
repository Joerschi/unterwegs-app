import 'package:flutter/material.dart';

import '../home_widget_sync.dart';
import '../system.dart';
import '../tracker.dart';

/// Prüfung vor der Tour: GPS, Standortfreigabe, Hintergrund, Mitteilungen.
class ChecksScreen extends StatefulWidget {
  const ChecksScreen({super.key});

  @override
  State<ChecksScreen> createState() => _ChecksScreenState();
}

class _ChecksScreenState extends State<ChecksScreen> with WidgetsBindingObserver {
  SystemChecks? _c;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // nach der Rückkehr aus den Android-Einstellungen neu prüfen
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final c = await SystemService.checks();
    if (!mounted) return;
    setState(() => _c = c);
    TourWidget.update(recording: Tracker.instance.recording, tour: Tracker.instance.tour);
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      appBar: AppBar(title: const Text('BEREIT FÜR DIE TOUR?')),
      body: c == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: (c.allOk ? Colors.green : Colors.orange).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  Text(c.allOk ? '✅' : '⚠️', style: const TextStyle(fontSize: 30)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      c.allOk
                          ? 'Alles bereit – die Aufzeichnung läuft auch mit ausgeschaltetem Bildschirm zuverlässig.'
                          : 'Noch nicht alles bereit. Tippe auf „Beheben“ – ich öffne dir die richtige Einstellung.',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              _row('📍', 'GPS / Standort', 'Muss eingeschaltet sein', c.gps,
                  () => SystemService.open('openLocationSettings')),
              _row('🔓', 'Standort-Freigabe', 'Die App darf den genauen Standort verwenden', c.permission, () async {
                final err = await Tracker.ensurePermission();
                if (err != null) SystemService.open('openAppSettings');
                _load();
              }),
              _row('🔋', 'Hintergrund-Aktivität', 'Akku-Optimierung aus – sonst kann Android die Aufzeichnung beenden',
                  c.battery, () => SystemService.open('requestBattery')),
              _row('🔔', 'Mitteilungen', 'Zeigen, dass gerade aufgezeichnet wird', c.notifications,
                  () => SystemService.open('openNotificationSettings')),
              const SizedBox(height: 16),
              const Text(
                'Tipp für Samsung: Einstellungen → Akku → Hintergrundnutzungslimits → '
                '„Unterwegs“ darf nicht bei den schlafenden Apps stehen.',
                style: TextStyle(fontSize: 12),
              ),
            ]),
    );
  }

  Widget _row(String icon, String title, String sub, bool ok, VoidCallback fix) => Card(
        child: ListTile(
          leading: Text(icon, style: const TextStyle(fontSize: 24)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(sub),
          trailing: ok
              ? const Icon(Icons.check_circle, color: Colors.green, size: 28)
              : FilledButton(onPressed: fix, child: const Text('Beheben')),
        ),
      );
}
