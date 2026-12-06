import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class AppRelease {
  final String version;
  final int build;
  final String notes;
  final String apkUrl;
  final String pageUrl;
  AppRelease(this.version, this.build, this.notes, this.apkUrl, this.pageUrl);
}

/// Version der App und Prüfung auf neue Versionen (GitHub-Releases).
class AppVersion {
  static const repo = 'Joerschi/unterwegs-app';
  static PackageInfo? _info;

  static Future<PackageInfo> info() async => _info ??= await PackageInfo.fromPlatform();

  static Future<String> label() async {
    final i = await info();
    return '${i.version} (Build ${i.buildNumber})';
  }

  static int _buildFromTag(String tag) =>
      int.tryParse(RegExp(r'(\d+)$').firstMatch(tag)?.group(1) ?? '') ?? 0;

  /// Neueste Version auf GitHub, oder null bei Fehler.
  static Future<AppRelease?> latest() async {
    try {
      final r = await http.get(
        Uri.parse('https://api.github.com/repos/$repo/releases/latest'),
        headers: {'Accept': 'application/vnd.github+json'},
      ).timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) return null;
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final tag = (j['tag_name'] as String?) ?? '';
      final name = (j['name'] as String?) ?? tag;
      final m = RegExp(r'(\d+\.\d+\.\d+)').firstMatch(name);
      final assets = (j['assets'] as List?) ?? [];
      final apk = assets.cast<Map<String, dynamic>>().firstWhere(
            (a) => (a['name'] as String? ?? '').endsWith('.apk'),
            orElse: () => {},
          );
      return AppRelease(
        m?.group(1) ?? '',
        _buildFromTag(tag),
        ((j['body'] as String?) ?? '').trim(),
        (apk['browser_download_url'] as String?) ??
            'https://github.com/$repo/releases/latest/download/unterwegs.apk',
        (j['html_url'] as String?) ?? 'https://github.com/$repo/releases/latest',
      );
    } catch (_) {
      return null;
    }
  }

  /// Gibt das neuere Release zurück, falls es eines gibt.
  static Future<AppRelease?> checkForUpdate() async {
    final rel = await latest();
    if (rel == null) return null;
    final current = int.tryParse((await info()).buildNumber) ?? 0;
    return rel.build > current ? rel : null;
  }

  static Future<void> showUpdateDialog(BuildContext context, AppRelease rel) async {
    final cur = await label();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Neue Version verfügbar'),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Installiert: $cur\nNeu: ${rel.version} (Build ${rel.build})'),
            if (rel.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Was ist neu:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(rel.notes.replaceAll('- ', '• ')),
            ],
            const SizedBox(height: 12),
            const Text('Die neue Version installiert sich über die bisherige – deine Touren und das Tagebuch bleiben.',
                style: TextStyle(fontSize: 12)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Später')),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(c);
              launchUrl(Uri.parse(rel.apkUrl), mode: LaunchMode.externalApplication);
            },
            icon: const Icon(Icons.download),
            label: const Text('Herunterladen'),
          ),
        ],
      ),
    );
  }
}
