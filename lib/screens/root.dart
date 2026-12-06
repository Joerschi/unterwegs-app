import 'dart:async';

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import '../backup.dart';
import '../home_widget_sync.dart';
import '../models.dart';
import '../storage.dart';
import '../tracker.dart';
import '../version.dart';
import 'tracking.dart';
import 'diary_list.dart';
import 'home.dart';

/// Startbildschirm mit Tagebuch und Touren.
class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  int _tab = 0;
  final _diaryKey = GlobalKey();
  final _toursKey = GlobalKey();

  StreamSubscription<Uri?>? _widgetSub;

  /// Tipp auf das Startbildschirm-Widget
  Future<void> _fromWidget(Uri? uri) async {
    if (uri == null || !mounted) return;
    final tracker = Tracker.instance;
    setState(() => _tab = 1);
    if (tracker.recording && tracker.tour != null) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrackingScreen(tour: tracker.tour!)));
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
            await Backup.saveAs();
          } catch (_) {}
        },
      ),
    ));
  }

  @override
  void dispose() {
    _widgetSub?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _widgetSub = HomeWidget.widgetClicked.listen(_fromWidget);
    HomeWidget.initiallyLaunchedFromHomeWidget().then(_fromWidget);
    TourWidget.update(recording: Tracker.instance.recording, tour: Tracker.instance.tour);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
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
          if (_tab == 0) DiaryListScreen(key: _diaryKey) else const SizedBox(),
          if (_tab == 1) HomeScreen(key: _toursKey) else const SizedBox(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'Tagebuch'),
          NavigationDestination(icon: Icon(Icons.terrain_outlined), selectedIcon: Icon(Icons.terrain), label: 'Touren'),
        ],
      ),
    );
  }
}
