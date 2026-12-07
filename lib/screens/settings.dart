import 'package:flutter/material.dart';

import '../backup.dart';
import '../lock.dart';
import '../steps.dart';
import '../storage.dart';
import '../version.dart';
import 'checks.dart';
import 'moto_apps.dart';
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
  bool _lock = false;
  String? _healthMsg;
  String _version = '';
  DateTime? _lastBackup;
  bool _backupBusy = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WpSettings.load().then((s) {
      _url.text = s.siteUrl;
      _user.text = s.user;
      _pass.text = s.password;
      if (mounted) setState(() {});
    });
    Backup.lastBackup().then((v) {
      if (mounted) setState(() => _lastBackup = v);
    });
    AppVersion.label().then((v) {
      if (mounted) setState(() => _version = v);
    });
    AppLock.isEnabled().then((v) {
      if (mounted) setState(() => _lock = v);
    });
  }

  Future<void> _toggleLock(bool v) async {
    if (v) {
      if (!await AppLock.available()) {
        setState(() => _healthMsg = null);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Auf diesem Handy ist keine Bildschirmsperre eingerichtet.')));
        }
        return;
      }
      if (!await AppLock.authenticate()) return;
    }
    await AppLock.setEnabled(v);
    if (mounted) setState(() => _lock = v);
  }

  Future<void> _backup(Future<BackupResult?> Function() action, String done) async {
    setState(() => _backupBusy = true);
    try {
      final r = await action();
      if (r != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$done: $r')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Fehler: $e')));
      }
    }
    final last = await Backup.lastBackup();
    if (mounted) {
      setState(() {
        _backupBusy = false;
        _lastBackup = last;
      });
    }
  }

  Future<void> _restore() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sicherung einlesen?'),
        content: const Text('Touren und Tagebuch aus der Sicherung werden übernommen. '
            'Einträge mit gleichem Datum bzw. gleicher Tour werden durch die Sicherung ersetzt, alles andere bleibt.\n\n'
            'Das Anwendungspasswort ist nicht in der Sicherung – bitte danach neu eintragen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Einlesen')),
        ],
      ),
    );
    if (ok != true) return;
    await _backup(Backup.restore, 'Wiederhergestellt');
    final s = await WpSettings.load();
    if (mounted) {
      setState(() {
        _url.text = s.siteUrl;
        _user.text = s.user;
      });
    }
  }

  Future<void> _checkUpdate() async {
    setState(() => _checking = true);
    final rel = await AppVersion.latest();
    final upd = await AppVersion.checkForUpdate();
    if (!mounted) return;
    setState(() => _checking = false);
    if (upd != null) {
      AppVersion.showUpdateDialog(context, upd);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(rel == null
              ? 'Konnte nicht prüfen – bist du online?'
              : 'Du hast die neueste Version ✓')));
    }
  }

  Future<void> _connectHealth() async {
    final err = await StepsService.ensureAccess(ask: true);
    final today = err == null ? await StepsService.forDay(DateTime.now()) : null;
    if (mounted) {
      setState(() => _healthMsg = err ?? 'Verbunden ✓ – heute ${today ?? 0} Schritte');
    }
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
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Unterwegs', style: Theme.of(context).textTheme.titleMedium),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.fact_check_outlined),
            title: const Text('Bereit für die Tour? (Prüfung)'),
            subtitle: const Text('GPS, Standort, Hintergrund, Mitteilungen'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChecksScreen())),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Text('🏍️', style: TextStyle(fontSize: 22)),
            title: const Text('Moto-Start'),
            subtitle: const Text('Apps, die mit einer Motorrad-Tour starten (Radio, Blitzer …)'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MotoAppsScreen())),
          ),
          const Divider(height: 32),
          Text('Privatsphäre', style: Theme.of(context).textTheme.titleMedium),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.fingerprint),
            title: const Text('App sperren'),
            subtitle: const Text('Mit Fingerabdruck, Gesicht oder PIN entsperren'),
            value: _lock,
            onChanged: _toggleLock,
          ),
          const Divider(height: 32),
          Text('Samsung Health', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          const Text('Die Schritte kommen über Health Connect. In Samsung Health unter '
              'Einstellungen → Health Connect die Synchronisation einschalten.'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _connectHealth,
            icon: const Icon(Icons.directions_walk),
            label: const Text('Schritte verbinden'),
          ),
          if (_healthMsg != null) Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_healthMsg!),
          ),
          const Divider(height: 32),
          Text('Webseite', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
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
          const Divider(height: 32),
          Text('Sicherung', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(_lastBackup == null
              ? 'Noch keine Sicherung erstellt.'
              : 'Letzte Sicherung: ${_lastBackup!.day}.${_lastBackup!.month}.${_lastBackup!.year}'),
          const SizedBox(height: 4),
          const Text('Sichert Touren, Tagebuch, Fotos und Einstellungen in eine ZIP-Datei. '
              'Fotos aus der Galerie bleiben in der Galerie und werden nur verknüpft.',
              style: TextStyle(fontSize: 12)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
              onPressed: _backupBusy
                  ? null
                  : () async {
                      setState(() => _backupBusy = true);
                      try {
                        await backupWithConfirm(context);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Fehler: $e')));
                        }
                      }
                      final last = await Backup.lastBackup();
                      if (mounted) {
                        setState(() {
                          _backupBusy = false;
                          _lastBackup = last;
                        });
                      }
                    },
              icon: const Icon(Icons.save_alt),
              label: const Text('Sichern'),
            ),
            OutlinedButton.icon(
              onPressed: _backupBusy ? null : () => _backup(() async => await Backup.share(), 'Gesichert'),
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('An Drive senden'),
            ),
            OutlinedButton.icon(
              onPressed: _backupBusy ? null : _restore,
              icon: const Icon(Icons.restore),
              label: const Text('Wiederherstellen'),
            ),
          ]),
          const Divider(height: 32),
          Text('Über die App', style: Theme.of(context).textTheme.titleMedium),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: const Text('Version'),
            subtitle: Text(_version.isEmpty ? '…' : _version),
            trailing: _checking
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : TextButton(onPressed: _checkUpdate, child: const Text('Nach Update suchen')),
          ),
        ],
      ),
    );
  }
}
