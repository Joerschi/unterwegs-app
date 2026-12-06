import 'package:flutter/material.dart';

import '../storage.dart';
import '../wordpress.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _url = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  String? _result;
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    WpSettings.load().then((s) {
      _url.text = s.siteUrl;
      _user.text = s.user;
      _pass.text = s.password;
      if (mounted) setState(() {});
    });
  }

  WpSettings get _current =>
      WpSettings(siteUrl: _url.text, user: _user.text, password: _pass.text);

  Future<void> _saveAndTest() async {
    setState(() {
      _busy = true;
      _result = null;
    });
    final s = _current;
    await s.save();
    try {
      final name = await WpClient(s).me();
      _ok = true;
      _result = 'Verbunden als $name ✓';
    } catch (e) {
      _ok = false;
      _result = '$e';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Webseite verbinden')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
                labelText: 'Adresse der Webseite', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _user,
            autocorrect: false,
            decoration: const InputDecoration(
                labelText: 'WordPress-Benutzername', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pass,
            obscureText: _hide,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Anwendungspasswort',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _hide = !_hide),
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _saveAndTest,
            icon: _busy
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.link),
            label: const Text('Speichern und testen'),
          ),
          if (_result != null) ...[
            const SizedBox(height: 12),
            Text(_result!,
                style: TextStyle(
                    color: _ok ? Colors.green.shade700 : Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 24),
          const Text('So bekommst du ein Anwendungspasswort',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text(
            '1. Im WordPress-Admin auf Benutzer → Profil gehen.\n'
            '2. Ganz unten bei „Anwendungspasswörter“ einen Namen eingeben, z. B. „Unterwegs-App“.\n'
            '3. „Neues Anwendungspasswort hinzufügen“ antippen und das angezeigte Passwort hier einfügen.\n\n'
            'Das ist nicht dein normales Login-Passwort. Du kannst es jederzeit im Profil widerrufen. '
            'Es wird verschlüsselt auf dem Handy gespeichert.',
          ),
        ],
      ),
    );
  }
}
