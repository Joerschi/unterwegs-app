import 'package:flutter/material.dart';

import '../version.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final rel = await AppVersion.checkForUpdate();
      if (rel != null && mounted) AppVersion.showUpdateDialog(context, rel);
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
