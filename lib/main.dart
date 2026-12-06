import 'package:flutter/material.dart';

import 'lock.dart';
import 'theme.dart';
import 'screens/root.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
      builder: (context, child) => LockGate(child: child ?? const SizedBox()),
      home: const RootScreen(),
    );
  }
}
