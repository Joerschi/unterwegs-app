import 'dart:isolate';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import 'models.dart';
import 'storage.dart';
import 'textgen.dart';

class WpException implements Exception {
  final String message;
  WpException(this.message);
  @override
  String toString() => message;
}

/// Spricht über die WordPress-REST-API mit howeverto.me.
/// Anmeldung per Anwendungspasswort (WP-Admin → Benutzer → Profil).
class WpPost {
  final int id;
  final String title;
  final String link;
  final DateTime date;
  final String status;
  final bool hasTrack;
  WpPost(this.id, this.title, this.link, this.date, this.status, this.hasTrack);

  factory WpPost.fromJson(Map<String, dynamic> j) {
    final t = j['title'];
    final title = t is Map ? ((t['raw'] ?? t['rendered']) as String? ?? '') : '';
    final meta = j['meta'];
    final track = meta is Map ? (meta['unterwegs_track'] as String? ?? '') : '';
    return WpPost(
      j['id'] as int,
      title.replaceAll(RegExp(r'<[^>]+>'), '').replaceAll('&#8211;', '–').replaceAll('&amp;', '&'),
      (j['link'] as String?) ?? '',
      DateTime.tryParse((j['date'] as String?) ?? '') ?? DateTime(2000),
      (j['status'] as String?) ?? '',
      track.length > 10,
    );
  }
}

class WpRaw {
  final String title, content, modified, status;
  WpRaw(this.title, this.content, this.modified, this.status);
}

class WpClient {
  final WpSettings s;
  WpClient(this.s);

  /// eine Verbindung für alle Anfragen (Keep-Alive) – spürbar schneller bei Fotos, Tags usw.
  static final http.Client _http = http.Client();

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
    final r = await _http
        .get(_u('/wp/v2/users/me', {'context': 'edit'}), headers: _auth)
        .timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) _fail(r);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    return (j['name'] as String?) ?? s.user;
  }

  /// Für die Webseite auf max. 2000 px verkleinern (schnellerer Upload, weniger Speicher auf dem Server).
  /// Läuft im Hintergrund-Isolate, damit die App flüssig bleibt.
  static Future<List<int>> _webBytes(String path) async {
    final raw = await File(path).readAsBytes();
    try {
      return await Isolate.run(() {
        final im = img.decodeImage(raw);
        if (im == null) return raw;
        final turned = (im.exif.imageIfd.orientation ?? 1) != 1;
        if (math.max(im.width, im.height) <= 2000 && !turned) return raw;
        final o = turned ? img.bakeOrientation(im) : im;
        final long = math.max(o.width, o.height);
        final r = long > 2000
            ? img.copyResize(o,
                width: o.width >= o.height ? 2000 : null,
                height: o.height > o.width ? 2000 : null,
                interpolation: img.Interpolation.average)
            : o;
        return img.encodeJpg(r, quality: 86);
      });
    } catch (_) {
      return raw;
    }
  }

  Future<(int, String)> uploadPhoto(TourPhoto p, String filename) async {
    final bytes = await _webBytes(p.path);
    final r = await _http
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
      try {
        await _http
            .post(
              _u('/wp/v2/media/$id'),
              headers: {..._auth, 'Content-Type': 'application/json'},
              body: jsonEncode({'caption': p.caption.trim(), 'alt_text': p.caption.trim()}),
            )
            .timeout(const Duration(seconds: 30));
      } catch (_) {}
    }
    return (id, url);
  }

  /// Lädt Fotos und Beitrag hoch. Gibt (Beitrags-ID, Link) zurück.
  Future<(int, String)> publishTour(
    Tour t, {
    required bool publish,
    int? steps,
    bool dataOnly = false,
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

    // 2. Kategorien und Angaben für Kopf/Info-Leiste
    onStatus?.call('Beitrag wird vorbereitet …');
    final categories = await _categoriesFor(t);
    final tagIds = dataOnly ? <int>[] : await _tagIds(t.tags);
    final info = await _info(t);

    // 3. Beitrag
    onStatus?.call('Beitrag wird erstellt …');
    final stats = t.stats;
    final body = {
      if (!dataOnly) 'title': t.displayTitle,
      if (!dataOnly) 'content': _buildContent(t),
      if (!dataOnly || publish) 'status': publish ? 'publish' : 'draft',
      // neue Beiträge bekommen das Datum der Tour (wichtig bei alten Touren)
      if (t.wpPostId == null) 'date': _wpDate(t.stats.start ?? t.created),
      if (categories.isNotEmpty && !dataOnly) 'categories': categories,
      if (tagIds.isNotEmpty) 'tags': tagIds,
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
        'unterwegs_info': jsonEncode(info),
      },
    };
    final route =
        t.wpPostId == null ? '/wp/v2/posts' : '/wp/v2/posts/${t.wpPostId}';
    final r = await _http
        .post(
          _u(route),
          headers: {..._auth, 'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(minutes: 2));
    if (r.statusCode != 200 && r.statusCode != 201) _fail(r);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    t.wpStatus = (j['status'] as String?) ?? (publish ? 'publish' : 'draft');
    t.wpModified = j['modified_gmt'] as String?;
    return (j['id'] as int, (j['link'] as String?) ?? _base);
  }

  static String _wpDate(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}T${two(d.hour)}:${two(d.minute)}:00';
  }

  /// Ergänzt bei einem bestehenden (eigenen) Beitrag nur die Strecke und Tourdaten.
  /// Text, Bilder und Gestaltung bleiben unverändert. Die Tour erscheint danach
  /// auf der Karte der Startseite.
  Future<void> attachTrack(Tour t, int postId) async {
    final body = {
      'meta': {
        'unterwegs_track': jsonEncode(_simplify(t.points)),
        'unterwegs_stats': jsonEncode({
          ...t.stats.toJson(),
          if (t.importSteps != null) 'steps': t.importSteps,
        }),
        'unterwegs_type': t.mapType,
        if (t.difficulty.isNotEmpty) 'unterwegs_difficulty': t.difficulty,
      },
    };
    final r = await _http
        .post(_u('/wp/v2/posts/$postId'), headers: {..._auth, 'Content-Type': 'application/json'}, body: jsonEncode(body))
        .timeout(const Duration(minutes: 1));
    if (r.statusCode != 200) _fail(r);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    t.wpPostId = postId;
    t.wpLink = j['link'] as String?;
    t.wpStatus = (j['status'] as String?) ?? 'publish';
    t.wpModified = j['modified_gmt'] as String?;
    t.wpExisting = true;
  }

  /// Aktueller Stand eines Beitrags (für den Änderungs-Check)
  Future<WpRaw> fetchRaw(int id) async {
    final r = await _http
        .get(_u('/wp/v2/posts/$id', {'context': 'edit', '_fields': 'id,title,content,modified_gmt,status'}),
            headers: _auth)
        .timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) _fail(r);
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    String raw(dynamic v) => v is Map ? ((v['raw'] ?? v['rendered']) as String? ?? '') : '';
    return WpRaw(raw(j['title']), raw(j['content']), (j['modified_gmt'] as String?) ?? '', (j['status'] as String?) ?? '');
  }

  /// Beitragsinhalt (Blöcke/HTML) zurück in App-Text: ## Überschrift, **fett**, Absätze
  static String contentToText(String html) {
    var s = html;
    s = s.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
    s = s.replaceAll(RegExp(r'\[unterwegs_(kopf|tour)[^\]]*\]'), '');
    s = s.replaceAllMapped(RegExp(r'<h[1-6][^>]*>(.*?)</h[1-6]>', dotAll: true), (m) => '\n\n## ${m[1]!.trim()}\n\n');
    s = s.replaceAllMapped(RegExp(r'<(strong|b)>(.*?)</\1>', dotAll: true), (m) => '**${m[2]}**');
    s = s.replaceAll(RegExp(r'<br\s*/?>'), '\n');
    s = s.replaceAll(RegExp(r'</p>'), '\n\n');
    s = s.replaceAll(RegExp(r'<[^>]+>'), '');
    const ent = {'&amp;': '&', '&lt;': '<', '&gt;': '>', '&quot;': '"', '&#039;': "'", '&#8217;': '’', '&#8211;': '–', '&nbsp;': ' '};
    ent.forEach((k, v) => s = s.replaceAll(k, v));
    s = s.split('\n').map((l) => l.trim()).join('\n');
    return s.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  }

  /// Beiträge rund um ein Datum (für den Abgleich beim Import)
  Future<List<WpPost>> postsAround(DateTime day, {int days = 4}) async {
    final a = day.subtract(Duration(days: days));
    final b = day.add(Duration(days: days + 1));
    return _posts({'after': _wpDate(a), 'before': _wpDate(b), 'per_page': '30'});
  }

  Future<List<WpPost>> searchPosts(String q) => _posts({'search': q, 'per_page': '20'});

  Future<List<WpPost>> _posts(Map<String, String> q) async {
    final r = await _http
        .get(
          _u('/wp/v2/posts', {
            ...q,
            'status': 'publish,draft,future,private',
            'context': 'edit',
            '_fields': 'id,title,link,date,status,meta',
          }),
          headers: _auth,
        )
        .timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) _fail(r);
    return (jsonDecode(r.body) as List).map((e) => WpPost.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Aktueller Status (veröffentlicht / Entwurf) für mehrere Beiträge
  Future<Map<int, String>> statuses(List<int> ids) async {
    if (ids.isEmpty) return {};
    final out = <int, String>{};
    for (var i = 0; i < ids.length; i += 50) {
      final chunk = ids.sublist(i, math.min(i + 50, ids.length));
      final r = await _http
          .get(
            _u('/wp/v2/posts', {
              'include': chunk.join(','),
              'per_page': '50',
              'status': 'publish,draft,future,pending,private,trash',
              'context': 'edit',
              '_fields': 'id,status',
            }),
            headers: _auth,
          )
          .timeout(const Duration(seconds: 30));
      // Antwort fehlerhaft → nichts behaupten (sonst würden Verknüpfungen fälschlich gelöscht)
      if (r.statusCode != 200) continue;
      for (final e in jsonDecode(r.body) as List) {
        out[(e as Map)['id'] as int] = e['status'] as String;
      }
      // nur bei gültiger Antwort: nicht gefundene IDs gibt es wirklich nicht mehr
      for (final id in chunk) {
        out.putIfAbsent(id, () => 'missing');
      }
    }
    return out;
  }

  /// Beitrag in den Papierkorb legen
  Future<void> trashPost(int id) async {
    final r = await _http
        .post(_u('/wp/v2/posts/$id', {'_method': 'DELETE'}), headers: _auth)
        .timeout(const Duration(seconds: 30));
    if (r.statusCode != 200 && r.statusCode != 410) _fail(r);
  }

  /// Kategorien wie auf der Webseite: Wanderung / Motorrad Touren / Urlaub (+ Schweiz)
  /// Tag-Namen → IDs; fehlende Tags werden auf der Webseite angelegt
  Future<List<int>> _tagIds(List<String> names) async {
    final out = <int>[];
    for (final name in names.take(10)) {
      try {
        final r = await _http
            .get(_u('/wp/v2/tags', {'search': name, 'per_page': '20', '_fields': 'id,name'}), headers: _auth)
            .timeout(const Duration(seconds: 20));
        int? id;
        if (r.statusCode == 200) {
          for (final e in jsonDecode(r.body) as List) {
            final n = _unesc((e as Map)['name'] as String? ?? '');
            if (n.toLowerCase() == name.toLowerCase()) id = e['id'] as int;
          }
        }
        if (id == null) {
          final c = await _http
              .post(_u('/wp/v2/tags'),
                  headers: {..._auth, 'Content-Type': 'application/json'}, body: jsonEncode({'name': name}))
              .timeout(const Duration(seconds: 20));
          if (c.statusCode == 200 || c.statusCode == 201) {
            id = (jsonDecode(c.body) as Map)['id'] as int?;
          } else if (c.statusCode == 400) {
            // gibt es schon (z. B. andere Schreibweise) – WordPress nennt die ID
            id = ((jsonDecode(c.body) as Map)['data'] as Map?)?['term_id'] as int?;
          }
        }
        if (id != null && !out.contains(id)) out.add(id);
      } catch (_) {}
    }
    return out;
  }

  static String _unesc(String s) => s
      .replaceAll('&amp;', '&')
      .replaceAll('&#8211;', '–')
      .replaceAll('&#039;', "'")
      .replaceAll('&quot;', '"');

  Future<List<int>> _categoriesFor(Tour t) async {
    final slugs = <String>[
      {'hike': 'wanderung', 'moto': 'motorrad-touren', 'trip': 'im-urlaub'}[t.mapType] ?? 'wanderung',
    ];
    final pts = t.points;
    if (pts.isNotEmpty) {
      final p = pts[pts.length ~/ 2];
      if (p.lat > 45.8 && p.lat < 47.85 && p.lon > 5.9 && p.lon < 10.55) slugs.add('schweiz');
    } else {
      slugs.add('schweiz');
    }
    try {
      final r = await _http
          .get(_u('/wp/v2/categories', {'slug': slugs.join(','), '_fields': 'id,slug'}), headers: _auth)
          .timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) return [];
      return (jsonDecode(r.body) as List).map((c) => (c as Map)['id'] as int).toList();
    } catch (_) {
      return [];
    }
  }

  /// Angaben für Überschrift, Steckbrief und Info-Leiste
  Future<Map<String, String>> _info(Tour t) async {
    String? start, top, end;
    final pts = t.points;
    if (pts.length >= 2) {
      final hi = pts.reduce((a, b) => a.ele >= b.ele ? a : b);
      final r = await Future.wait([
        Places.village(pts.first.lat, pts.first.lon),
        Places.name(hi.lat, hi.lon, zoom: 16),
        Places.village(pts.last.lat, pts.last.lon),
      ]);
      start = r[0];
      top = r[1];
      end = r[2];
    }
    final round = pts.length > 1 && haversine(pts.first.lat, pts.first.lon, pts.last.lat, pts.last.lon) < 500;
    final m = t.created.month;
    final season = m >= 3 && m <= 5
        ? 'Frühlingstag'
        : m >= 6 && m <= 8
            ? 'Sommertag'
            : m >= 9 && m <= 11
                ? 'Herbsttag'
                : 'Wintertag';
    final ziel = top ?? end ?? '';
    final captions = t.photos.map((p) => p.caption.trim()).where((c) => c.isNotEmpty).toList();
    String route = '';
    if (start != null) {
      route = round ? 'Rundtour ab $start' : (end != null && end != start ? '$start → $end' : 'ab $start');
    }
    String subtitle = t.subtitle.trim();
    if (subtitle.isEmpty && start != null) {
      subtitle = ziel.isNotEmpty && ziel != start ? 'Von $start auf $ziel' : route;
    }
    final highlight = t.highlight.trim().isNotEmpty
        ? t.highlight.trim()
        : (captions.isNotEmpty ? captions.first : ziel);
    return {
      'headline': t.displayTitle,
      if (subtitle.isNotEmpty) 'subtitle': subtitle,
      if (ziel.isNotEmpty) 'ziel': ziel,
      if (route.isNotEmpty) 'route': route,
      'wann_sub': season,
      if (highlight.isNotEmpty) 'highlight': highlight,
      if (captions.length > 1 && highlight == captions.first) 'highlight_sub': captions[1],
    };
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

  /// **fett** → <strong>
  static String _bold(String s) => s.replaceAllMapped(RegExp(r'\*\*(.+?)\*\*'), (m) => '<strong>${m[1]}</strong>');

  static String _esc(String s) => const HtmlEscape(HtmlEscapeMode.element).convert(s);

  static String _buildContent(Tour t) {
    final b = StringBuffer();
    b.writeln('<!-- wp:shortcode -->\n[unterwegs_kopf]\n<!-- /wp:shortcode -->\n');
    // Zeilenweise: „## “ = Zwischenüberschrift, Leerzeile = neuer Absatz
    final para = <String>[];
    void flush() {
      final txt = para.join('\n').trim();
      para.clear();
      if (txt.isEmpty || txt == '---') return;
      b.writeln('<!-- wp:paragraph -->');
      b.writeln('<p>${_bold(_esc(txt)).replaceAll('\n', '<br>')}</p>');
      b.writeln('<!-- /wp:paragraph -->\n');
    }

    for (final raw in t.text.split('\n')) {
      final line = raw.trimRight();
      if (line.trim().startsWith('## ')) {
        flush();
        final h = line.trim().substring(3).replaceAll('**', '').trim();
        b.writeln('<!-- wp:heading {"level":3} -->');
        b.writeln('<h3 class="wp-block-heading">${_esc(h)}</h3>');
        b.writeln('<!-- /wp:heading -->\n');
      } else if (line.trim().isEmpty) {
        flush();
      } else {
        para.add(line.trim());
      }
    }
    flush();
    b.writeln('<!-- wp:shortcode -->\n[unterwegs_tour]\n<!-- /wp:shortcode -->');
    return b.toString();
  }

}
