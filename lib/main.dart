import 'package:flutter/material.dart';

import 'lock.dart';
import 'screens/root.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const UnterwegsApp());
}

class UnterwegsApp extends StatelessWidget {
  const UnterwegsApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF2E6B3F); // Waldgrün
    return MaterialApp(
      title: 'Unterwegs',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme:
            ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
        useMaterial3: true,
      ),
      builder: (context, child) => LockGate(child: child ?? const SizedBox()),
      home: const RootScreen(),
    );
  }
}
