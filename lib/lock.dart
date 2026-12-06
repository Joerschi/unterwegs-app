import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-Sperre mit Fingerabdruck / Gesicht / Geräte-PIN.
class AppLock {
  static final _auth = LocalAuthentication();

  static Future<bool> isEnabled() async =>
      (await SharedPreferences.getInstance()).getBool('appLock') ?? false;

  static Future<void> setEnabled(bool v) async =>
      (await SharedPreferences.getInstance()).setBool('appLock', v);

  static Future<bool> available() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Tagebuch entsperren',
        options: const AuthenticationOptions(stickyAuth: true, biometricOnly: false),
      );
    } catch (_) {
      return false;
    }
  }
}

/// Legt sich über die App, solange sie gesperrt ist.
class LockGate extends StatefulWidget {
  final Widget child;
  const LockGate({super.key, required this.child});

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  bool _locked = true;
  bool _checking = true;
  bool _authInProgress = false;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _init() async {
    final on = await AppLock.isEnabled();
    setState(() {
      _locked = on;
      _checking = false;
    });
    if (on) _unlock();
  }

  Future<void> _unlock() async {
    if (_authInProgress) return;
    _authInProgress = true;
    final ok = await AppLock.authenticate();
    _authInProgress = false;
    if (ok && mounted) setState(() => _locked = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    // Kamera, Teilen und der Fingerabdruck-Dialog lassen die App kurz in den Hintergrund –
    // daher erst nach 2 Minuten wieder sperren.
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final p = _pausedAt;
      _pausedAt = null;
      if (p != null &&
          DateTime.now().difference(p) > const Duration(minutes: 2) &&
          await AppLock.isEnabled() &&
          mounted) {
        setState(() => _locked = true);
        _unlock();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      widget.child,
      if (_checking) const Positioned.fill(child: ColoredBox(color: Colors.black)),
      if (!_checking && _locked) Positioned.fill(child: _lockScreen(context)),
    ]);
  }

  Widget _lockScreen(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.lock_outline, size: 64, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          const Text('Unterwegs ist gesperrt'),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _unlock,
            icon: const Icon(Icons.fingerprint),
            label: const Text('Entsperren'),
          ),
        ]),
      ),
    );
  }
}
