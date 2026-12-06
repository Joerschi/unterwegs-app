import 'package:flutter/material.dart';

import '../format.dart';
import '../storage.dart';
import '../wordpress.dart';

/// Wählt einen bestehenden Beitrag auf howeverto.me (Vorschläge rund ums Tourdatum + Suche).
class PostPicker extends StatefulWidget {
  final DateTime day;
  final String hint;
  const PostPicker({super.key, required this.day, this.hint = ''});

  static Future<WpPost?> show(BuildContext context, DateTime day, {String hint = ''}) =>
      showModalBottomSheet<WpPost>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => FractionallySizedBox(heightFactor: 0.85, child: PostPicker(day: day, hint: hint)),
      );

  @override
  State<PostPicker> createState() => _PostPickerState();
}

class _PostPickerState extends State<PostPicker> {
  List<WpPost> _posts = [];
  bool _loading = true;
  String? _error;
  final _q = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({String? query}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await WpSettings.load();
      if (!s.complete) throw WpException('Bitte zuerst in den Einstellungen die Webseite verbinden.');
      final c = WpClient(s);
      final res = query != null && query.trim().isNotEmpty
          ? await c.searchPosts(query.trim())
          : await c.postsAround(widget.day, days: 10);
      res.sort((a, b) => (a.date.difference(widget.day).abs()).compareTo(b.date.difference(widget.day).abs()));
      if (mounted) setState(() => _posts = res);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Bestehenden Beitrag wählen', style: tt.titleMedium),
        const SizedBox(height: 4),
        Text('Vorschläge rund um den ${fmtDate(widget.day)}. Der Beitrag bleibt, wie er ist – die App ergänzt nur die Strecke.',
            style: tt.bodySmall),
        const SizedBox(height: 10),
        TextField(
          controller: _q,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: widget.hint.isNotEmpty ? 'z. B. ${widget.hint}' : 'Beitrag suchen',
            prefixIcon: const Icon(Icons.search),
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          onSubmitted: (v) => _load(query: v),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(_error!, textAlign: TextAlign.center))
                  : _posts.isEmpty
                      ? const Center(child: Text('Keine Beiträge gefunden. Versuch es mit der Suche.'))
                      : ListView.separated(
                          itemCount: _posts.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final p = _posts[i];
                            final days = p.date.difference(widget.day).inDays;
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(p.title.isEmpty ? '(ohne Titel)' : p.title),
                              subtitle: Text([
                                fmtDate(p.date),
                                if (days != 0) '${days > 0 ? '+' : ''}$days Tage',
                                p.status == 'publish' ? 'veröffentlicht' : p.status == 'draft' ? 'Entwurf' : p.status,
                                if (p.hasTrack) 'hat schon eine Strecke',
                              ].join(' · ')),
                              trailing: const Icon(Icons.link),
                              onTap: () => Navigator.pop(context, p),
                            );
                          },
                        ),
        ),
      ]),
    );
  }
}
