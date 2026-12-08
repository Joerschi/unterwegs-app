import 'dart:async';

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import '../bt.dart';
import '../radio.dart';
import '../shared_import.dart';
import '../system.dart';

import '../backup.dart';
import '../home_widget_sync.dart';
import '../models.dart';
import '../storage.dart';
import '../tracker.dart';
import '../version.dart';
import 'tracking.dart';
import '../tour_actions.dart';
import 'checks.dart';
import 'stats.dart';
import 'timeline.dart';

/// Startbildschirm: Zeitleiste (Tagebuch + Touren) und Statistik.
class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> with WidgetsBindingObserver {
  int _tab = 0;

  StreamSubscription<Uri?>? _widgetSub;

  /// Tipp auf das Startbildschirm-Widget
  Future<void> _fromWidget(Uri? uri) async {
    if (uri == null || !mounted) return;
    final tracker = Tracker.instance;
    setState(() => _tab = 0);
    if (uri.host == 'check') {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChecksScreen()));
      return;
    }
    if (uri.host == 'radio') {
      // aus der Headset-Benachrichtigung: nur das Radio starten
      UwRadio.instance.play();
      return;
    }
    if (tracker.recording && tracker.tour != null) {
      if (uri.host == 'moto' && await UwRadio.enabled() && !UwRadio.instance.active) UwRadio.instance.play();
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrackingScreen(tour: tracker.tour!)));
      return;
    }
    if (uri.host == 'check') {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChecksScreen()));
      return;
    }
    if (uri.host == 'moto') {
      await startMotoTour(context);
      return;
    }
    if (uri.host != 'start') return;
    final t = Tour.create();
    await TourStore.instance.save(t);
    if (!mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => TrackingScreen(tour: t, autoStart: true)));
  }

  /// Erinnert an eine Sicherung, wenn die letzte älter als 7 Tage ist.
  Future<void> _remindBackup() async {
    final tours = await TourStore.instance.loadAll();
    if (tours.isEmpty) return;
    final last = await Backup.lastBackup();
    if (last != null && DateTime.now().difference(last).inDays < 7) return;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 8),
      content: Text(last == null
          ? 'Du hast noch keine Sicherung. Jetzt Touren und Tagebuch sichern?'
          : 'Letzte Sicherung vor ${DateTime.now().difference(last).inDays} Tagen.'),
      action: SnackBarAction(
        label: 'SICHERN',
        onPressed: () async {
          try {
            await backupWithConfirm(context);
          } catch (_) {}
        },
      ),
    ));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Widget-Prüfungen aktualisieren, wenn man zur App zurückkommt
    if (state == AppLifecycleState.resumed) {
      TourWidget.update(recording: Tracker.instance.recording, tour: Tracker.instance.tour);
      SharedImport.check(context);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _widgetSub?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _widgetSub = HomeWidget.widgetClicked.listen(_fromWidget);
    // Headset verbunden, während die App läuft → direkt ausführen
    BtHeadset.events.setMethodCallHandler((call) async {
      if (call.method == 'connected') {
        await _fromWidget(Uri.parse(call.arguments == 'moto' ? 'unterwegs://moto' : 'unterwegs://radio'));
      } else if (call.method == 'disconnected') {
        // Headset weg → Radio aus (sonst plärrt es aus dem Handy-Lautsprecher)
        if (UwRadio.instance.active) await UwRadio.instance.stop();
      }
      return null;
    });
    HomeWidget.initiallyLaunchedFromHomeWidget().then((uri) async {
      if (uri == null) return;
      // Nur ausführen, wenn wirklich gerade aufs Widget getippt wurde – nicht wenn Android
      // die App aus „Zuletzt verwendet“ neu aufbaut (sonst entsteht immer wieder eine neue Tour).
      final fresh = await SystemService.freshLaunch();
      await SystemService.consumeLaunch();
      if (fresh) _fromWidget(uri);
    });
    TourWidget.update(recording: Tracker.instance.recording, tour: Tracker.instance.tour);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await SharedImport.check(context);
      if (!mounted) return;
      final rel = await AppVersion.checkForUpdate();
      if (rel != null && mounted) {
        await AppVersion.showUpdateDialog(context, rel);
      }
      await _remindBackup();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          // Neu aufbauen beim Wechsel, damit neue Touren/Einträge erscheinen
          if (_tab == 0) const TimelineScreen() else const SizedBox(),
          if (_tab == 1) const StatsScreen() else const SizedBox(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'Tagebuch'),
          NavigationDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights), label: 'Statistik'),
        ],
      ),
    );
  }
}
