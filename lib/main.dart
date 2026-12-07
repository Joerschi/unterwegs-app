import 'package:flutter/material.dart';

import 'lock.dart';
import 'radio.dart';
import 'theme.dart';
import 'screens/root.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await UwRadio.init();
  runApp(const UnterwegsApp());
}

class UnterwegsApp extends StatelessWidget {
  const UnterwegsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Unterwegs',
      debugShowCheckedModeBanner: false,
      theme: Brand.theme(Brightness.light),
      darkTheme: Brand.theme(Brightness.dark),
      // Android 15 zeichnet bis unter die Navigationsleiste – unten Platz lassen,
      // damit nichts abgeschnitten wird.
      builder: (context, child) => ColoredBox(
        color: Brand.ink,
        child: SafeArea(
          top: false,
          child: LockGate(child: child ?? const SizedBox()),
        ),
      ),
      home: const RootScreen(),
    );
  }
}
