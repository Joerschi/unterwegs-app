import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import 'models.dart';
import 'storage.dart';

class WpException implements Exception {
  final String message;
  WpException(this.message);
  @override
  String toString() => message;
}

/// Spricht über die WordPress-REST-API mit howeverto.me.
/// Anmeldung per Anwendungspasswort (WP-Admin → Benutzer → Profil).
class WpClient {
  final WpSettings s;
  WpClient(this.s);

  String get _base => s.siteUrl.trim().replaceAll(RegExp(r'/+$'), '');

  // ?rest_route= funktioniert auch ohne „schöne“ Permalinks
  Uri _u(String route, [Map<String, String>? query]) =>
      Uri.parse('$_base/').replace(queryParameters: {
        'rest_route': route,
        ...?query,
      });

  Map<String, String> get _auth => {
        'Authorization':
            'Basic ${base64Encode(utf8.encode('${s.user.trim()}:${s.password.replaceAll(' ', '')}'))}',
      };

  Never _fail(http.Response r) {
    String msg = 'HTTP ${r.statusCode}';
    String code = '';
    try {
      final j = jsonDecode(r.body);
      if (j is Map && j['message'] != null) msg = '${j['message']} ($msg)';
      if (j is Map && j['code'] is String) code = j['code'] as String;
    } catch (_) {}
    if (code == 'rest_not_logged_in') {
      msg = 'Die Webseite hat die Anmeldung gar nicht erhalten. Meist sind Anwendungspasswörter '
          'abgeschaltet (z. B. durch Wordfence: Login Security → Einstellungen → '
          '„WordPress-Anwendungspasswörter deaktivieren“ ausschalten) oder der Server filtert die Anmeldung heraus.';
    } else if (code == 'invalid_username' || code == 'incorrect_password' || code == 'invalid_email') {
      msg = 'Benutzername oder Anwendungspasswort stimmt nicht. Wichtig: nicht das normale Login-Passwort, '
          'sondern ein Anwendungspasswort aus WordPress → Benutzer → Profil.';
    } else if (r.statusCode == 401 || r.statusCode == 403) {
      msg = 'Anmeldung abgelehnt: $msg';
    }
    throw WpException(msg);
  }

  /// Prüft die Verbindung und gibt den Anzeigenamen zurück.
  Future<String> me() async {
    final r = await http
        .get(_u('/wp/v2/users/me', {'context': 'edit'}), headers: _auth)
        .timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) _fail(r);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    return (j['name'] as String?) ?? s.user;
  }

  Future<(int, String)> uploadPhoto(TourPhoto p, String filename) async {
    final bytes = await File(p.path).readAsBytes();
    final r = await http
        .post(
          _u('/wp/v2/media'),
          headers: {
            ..._auth,
            'Content-Type': 'image/jpeg',
            'Content-Disposition': 'attachment; filename="$filename"',
          },
          body: bytes,
        )
        .timeout(const Duration(minutes: 3));
    if (r.statusCode != 201) _fail(r);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final id = j['id'] as int;
    final url = (j['source_url'] as String?) ?? '';
    if (p.caption.trim().isNotEmpty) {
      await http.post(
        _u('/wp/v2/media/$id'),
        headers: {..._auth, 'Content-Type': 'application/json'},
        body: jsonEncode({'caption': p.caption.trim(), 'alt_text': p.caption.trim()}),
      );
    }
    return (id, url);
  }

  /// Lädt Fotos und Beitrag hoch. Gibt (Beitrags-ID, Link) zurück.
  Future<(int, String)> publishTour(
    Tour t, {
    required bool publish,
    int? steps,
    void Function(String status)? onStatus,
  }) async {
    // 1. Fotos
    for (var i = 0; i < t.photos.length; i++) {
      final p = t.photos[i];
      if (p.wpId != null) continue;
      onStatus?.call('Foto ${i + 1} von ${t.photos.length} wird hochgeladen …');
      final (id, url) = await uploadPhoto(p, 'tour-${t.id}-${i + 1}.jpg');
      p.wpId = id;
      p.wpUrl = url;
      await TourStore.instance.save(t);
    }

    // 2. Beitrag
    onStatus?.call('Beitrag wird erstellt …');
    final stats = t.stats;
    final body = {
      'title': t.displayTitle,
      'content': _buildContent(t),
      'status': publish ? 'publish' : 'draft',
      if (t.photos.isNotEmpty) 'featured_media': t.photos.first.wpId,
      'meta': {
        'unterwegs_track': jsonEncode(_simplify(t.points)),
        'unterwegs_stats': jsonEncode({
          ...stats.toJson(),
          if (steps != null) 'steps': steps,
          if (t.importCalories != null) 'calories': t.importCalories,
          if (t.activity.isNotEmpty) 'activity': t.activity,
        }),
        'unterwegs_photos': jsonEncode(t.photos
            .where((p) => p.wpId != null)
            .map((p) => {
                  'id': p.wpId,
                  'url': p.wpUrl,
                  'lat': p.lat,
                  'lon': p.lon,
                  'caption': p.caption,
                })
            .toList()),
        'unterwegs_difficulty': t.difficulty,
        'unterwegs_type': t.mapType,
      },
    };
    final route =
        t.wpPostId == null ? '/wp/v2/posts' : '/wp/v2/posts/${t.wpPostId}';
    final r = await http
        .post(
          _u(route),
          headers: {..._auth, 'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(minutes: 2));
    if (r.statusCode != 200 && r.statusCode != 201) _fail(r);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    return (j['id'] as int, (j['link'] as String?) ?? _base);
  }

  /// Beitrag in den Papierkorb legen
  Future<void> trashPost(int id) async {
    final r = await http
        .post(_u('/wp/v2/posts/$id', {'_method': 'DELETE'}), headers: _auth)
        .timeout(const Duration(seconds: 30));
    if (r.statusCode != 200 && r.statusCode != 410) _fail(r);
  }

  String editLink(int postId) => '$_base/wp-admin/post.php?post=$postId&action=edit';

  /// höchstens ~2500 Punkte: [lat, lon, ele]
  static List<List<double>> _simplify(List<TrackPoint> pts) {
    if (pts.isEmpty) return [];
    final step = math.max(1, (pts.length / 2500).ceil());
    final out = <List<double>>[];
    for (var i = 0; i < pts.length; i += step) {
      final p = pts[i];
      out.add([p.lat, p.lon, (p.ele * 10).round() / 10]);
    }
    final last = pts.last;
    if (out.last[0] != last.lat || out.last[1] != last.lon) {
      out.add([last.lat, last.lon, (last.ele * 10).round() / 10]);
    }
    return out;
  }

  static String _esc(String s) => const HtmlEscape(HtmlEscapeMode.element).convert(s);

  static String _buildContent(Tour t) {
    final b = StringBuffer();
    for (final para in t.text.trim().split(RegExp(r'\n\s*\n'))) {
      if (para.trim().isEmpty) continue;
      b.writeln('<!-- wp:paragraph -->');
      b.writeln('<p>${_esc(para.trim()).replaceAll('\n', '<br>')}</p>');
      b.writeln('<!-- /wp:paragraph -->\n');
    }
    b.writeln('<!-- wp:shortcode -->\n[unterwegs_tour]\n<!-- /wp:shortcode -->\n');
    for (final p in t.photos) {
      if (p.wpId == null) continue;
      final cap = p.caption.trim();
      b.writeln('<!-- wp:image {"id":${p.wpId},"sizeSlug":"large"} -->');
      b.write('<figure class="wp-block-image size-large">'
          '<img src="${p.wpUrl}" alt="${_esc(cap).replaceAll('"', '&quot;')}" class="wp-image-${p.wpId}"/>');
      if (cap.isNotEmpty) {
        b.write('<figcaption class="wp-element-caption">${_esc(cap)}</figcaption>');
      }
      b.writeln('</figure>');
      b.writeln('<!-- /wp:image -->\n');
    }
    return b.toString();
  }
}
