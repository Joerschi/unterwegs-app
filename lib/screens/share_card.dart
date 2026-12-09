import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../theme.dart';

/// Story-Editor (9:16) für WhatsApp-Status oder Instagram-Story:
/// Titel frei wählbar, verschiebbar und farbig, Datum/Fakten/Text einzeln an/aus,
/// Text vorschlagen lassen, Sticker verschieben – dann über Android teilen.
class ShareCardScreen extends StatefulWidget {
  final String title;
  final String subtitle;
  final List<String> facts;
  final List<File> photos;
  final String text;
  final String sticker;

  /// liefert einen Textvorschlag (optional)
  final Future<String> Function()? suggestText;

  const ShareCardScreen({
    super.key,
    required this.title,
    this.subtitle = '',
    this.facts = const [],
    this.photos = const [],
    this.text = '',
    this.sticker = '',
    this.suggestText,
  });

  @override
  State<ShareCardScreen> createState() => _ShareCardScreenState();
}

const _colors = <Color>[
  Colors.white,
  Brand.orange,
  Color(0xFFFFD600),
  Color(0xFF7EC636),
  Color(0xFF111111),
];

class _ShareCardScreenState extends State<ShareCardScreen> {
  final _key = GlobalKey();
  late final _title = TextEditingController(text: widget.title);
  late final _text = TextEditingController(text: widget.text);
  int _photo = 0; // -1 = kein Foto (Einzelbild)
  bool _collage = false;
  final List<int> _sel = []; // Auswahl für Collage / Serie (Reihenfolge = Antippen)
  bool _showDate = true;
  bool _showText = false;
  bool _showBrand = true;
  bool _upper = true;
  late final Set<int> _facts = {for (var i = 0; i < widget.facts.length; i++) i};
  int _color = 0;
  double _size = 30;
  Alignment _block = const Alignment(-1, 0.85); // Textblock (Titel, Datum, Text, Fakten)
  late String _sticker = widget.sticker;
  Alignment _stickerPos = const Alignment(0.9, -0.88);
  bool _busy = false;
  bool _suggesting = false;

  @override
  void initState() {
    super.initState();
    if (widget.photos.isEmpty) {
      _photo = -1;
    } else {
      _sel.add(0);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<XFile> _capture(int n) async {
    final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/unterwegs-story-${DateTime.now().millisecondsSinceEpoch}-$n.png');
    await f.writeAsBytes(bytes!.buffer.asUint8List());
    return XFile(f.path, mimeType: 'image/png');
  }

  /// Einzelbild oder – bei mehreren ausgewählten Fotos – auf Wunsch eine Serie (je Foto ein Story-Bild)
  Future<void> _share() async {
    var series = false;
    if (!_collage && _sel.length > 1) {
      final r = await showModalBottomSheet<String>(
        context: context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Nur dieses Bild teilen'),
              onTap: () => Navigator.pop(c, 'one'),
            ),
            ListTile(
              leading: const Icon(Icons.burst_mode_outlined),
              title: Text('Als Serie teilen (${_sel.length} Story-Bilder)'),
              subtitle: const Text('Jedes ausgewählte Foto mit gleichem Titel und Stil'),
              onTap: () => Navigator.pop(c, 'all'),
            ),
          ]),
        ),
      );
      if (r == null) return;
      series = r == 'all';
    }
    setState(() => _busy = true);
    try {
      final files = <XFile>[];
      if (series) {
        final keep = _photo;
        for (var i = 0; i < _sel.length; i++) {
          setState(() => _photo = _sel[i]);
          await WidgetsBinding.instance.endOfFrame;
          await Future<void>.delayed(const Duration(milliseconds: 250)); // Bild laden lassen
          files.add(await _capture(i));
        }
        setState(() => _photo = keep);
      } else {
        files.add(await _capture(0));
      }
      await SharePlus.instance.share(ShareParams(files: files));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Teilen fehlgeschlagen: $e')));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _suggest() async {
    final f = widget.suggestText;
    if (f == null) return;
    setState(() => _suggesting = true);
    try {
      final t = await f();
      if (!mounted) return;
      setState(() {
        _text.text = t;
        _showText = true;
      });
    } catch (_) {}
    if (mounted) setState(() => _suggesting = false);
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo < 0 || widget.photos.isEmpty ? null : widget.photos[_photo % widget.photos.length];
    final collage = _collage ? [for (final i in _sel.take(4)) widget.photos[i]] : <File>[];
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Story'),
          actions: [
            IconButton(
              tooltip: 'Teilen',
              onPressed: _busy ? null : _share,
              icon: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.share),
            ),
          ],
        ),
        body: Column(children: [
          Expanded(
            flex: 6,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: RepaintBoundary(
                    key: _key,
                    child: _Card(
                      photo: photo,
                      collage: collage,
                      title: _upper ? _title.text.toUpperCase() : _title.text,
                      subtitle: _showDate ? widget.subtitle : '',
                      facts: [for (var i = 0; i < widget.facts.length; i++) if (_facts.contains(i)) widget.facts[i]],
                      text: _showText ? _text.text : '',
                      sticker: _sticker,
                      color: _colors[_color],
                      size: _size,
                      brand: _showBrand,
                      block: _block,
                      stickerPos: _stickerPos,
                      onMoveBlock: (a) => setState(() => _block = a),
                      onMoveSticker: (a) => setState(() => _stickerPos = a),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const Text('Titel und Sticker lassen sich mit dem Finger verschieben',
              style: TextStyle(fontSize: 11)),
          const TabBar(tabs: [
            Tab(text: 'Titel'),
            Tab(text: 'Text'),
            Tab(text: 'Infos'),
            Tab(text: 'Bild'),
          ]),
          Expanded(
            flex: 4,
            child: TabBarView(children: [
              _titleTab(),
              _textTab(),
              _factsTab(),
              _imageTab(),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _titleTab() => ListView(padding: const EdgeInsets.all(12), children: [
        TextField(
          controller: _title,
          decoration: const InputDecoration(labelText: 'Titel', isDense: true, border: OutlineInputBorder()),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        Row(children: [
          for (var i = 0; i < _colors.length; i++)
            GestureDetector(
              onTap: () => setState(() => _color = i),
              child: Container(
                margin: const EdgeInsets.only(right: 10),
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _colors[i],
                  shape: BoxShape.circle,
                  border: Border.all(color: _color == i ? Brand.orange : Colors.grey, width: _color == i ? 3 : 1),
                ),
              ),
            ),
          const Spacer(),
          FilterChip(
            label: const Text('GROSS'),
            selected: _upper,
            onSelected: (v) => setState(() => _upper = v),
          ),
        ]),
        Row(children: [
          const Text('Grösse'),
          Expanded(
            child: Slider(
              value: _size,
              min: 18,
              max: 54,
              onChanged: (v) => setState(() => _size = v),
            ),
          ),
        ]),
        Wrap(spacing: 8, children: [
          ActionChip(label: const Text('Oben'), onPressed: () => setState(() => _block = const Alignment(-1, -0.75))),
          ActionChip(label: const Text('Mitte'), onPressed: () => setState(() => _block = const Alignment(0, 0))),
          ActionChip(label: const Text('Unten'), onPressed: () => setState(() => _block = const Alignment(-1, 0.85))),
        ]),
      ]);

  Widget _textTab() => ListView(padding: const EdgeInsets.all(12), children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Text anzeigen'),
          value: _showText,
          onChanged: (v) => setState(() => _showText = v),
        ),
        TextField(
          controller: _text,
          minLines: 3,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
              hintText: 'Ein paar Worte zur Story …', isDense: true, border: OutlineInputBorder()),
          onChanged: (_) => setState(() => _showText = _text.text.trim().isNotEmpty),
        ),
        if (widget.suggestText != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _suggesting ? null : _suggest,
              icon: _suggesting
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.auto_awesome),
              label: const Text('Text vorschlagen'),
            ),
          ),
      ]);

  Widget _factsTab() => ListView(padding: const EdgeInsets.all(12), children: [
        if (widget.subtitle.isNotEmpty)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Datum anzeigen'),
            subtitle: Text(widget.subtitle),
            value: _showDate,
            onChanged: (v) => setState(() => _showDate = v),
          ),
        if (widget.facts.isNotEmpty) ...[
          const Text('Angaben (antippen zum Ein-/Ausblenden)'),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (var i = 0; i < widget.facts.length; i++)
              FilterChip(
                label: Text(widget.facts[i]),
                selected: _facts.contains(i),
                onSelected: (v) => setState(() => v ? _facts.add(i) : _facts.remove(i)),
              ),
          ]),
        ],
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('HOWEVERTO.ME anzeigen'),
          value: _showBrand,
          onChanged: (v) => setState(() => _showBrand = v),
        ),
      ]);

  Widget _imageTab() => ListView(padding: const EdgeInsets.all(12), children: [
        if (widget.photos.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Ein Bild'), icon: Icon(Icons.crop_portrait)),
                ButtonSegment(value: true, label: Text('Collage'), icon: Icon(Icons.grid_view)),
              ],
              selected: {_collage},
              onSelectionChanged: (v) => setState(() {
                _collage = v.first;
                if (_collage && _sel.length < 2) {
                  _sel
                    ..clear()
                    ..addAll(List.generate(widget.photos.length.clamp(0, 4), (i) => i));
                }
              }),
            ),
          ),
        Text(
            _collage
                ? 'Bis zu 4 Fotos antippen (Reihenfolge = Antippen)'
                : 'Foto antippen – mehrere markieren, um sie als Serie zu teilen (lange drücken)',
            style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        SizedBox(
          height: 72,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            if (!_collage) _thumb(-1, null),
            for (var i = 0; i < widget.photos.length; i++) _thumb(i, widget.photos[i]),
          ]),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 52,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final s in ['', ...Stickers.all])
              GestureDetector(
                onTap: () => setState(() => _sticker = s),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: _sticker == s ? Brand.orange : Colors.transparent, width: 3),
                  ),
                  child: s.isEmpty
                      ? const SizedBox(width: 40, height: 40, child: Icon(Icons.block))
                      : Sticker(s, size: 40),
                ),
              ),
          ]),
        ),
      ]);

  void _toggleSel(int i) {
    if (i < 0) return;
    if (_sel.contains(i)) {
      if (_sel.length > 1) _sel.remove(i);
    } else if (!_collage || _sel.length < 4) {
      _sel.add(i);
    }
  }

  Widget _thumb(int i, File? f) {
    final active = _collage ? _sel.contains(i) : _photo == i;
    final num = _sel.indexOf(i);
    return GestureDetector(
        onTap: () => setState(() {
          if (_collage) {
            _toggleSel(i);
          } else {
            _photo = i;
            if (i >= 0 && !_sel.contains(i)) {
              _sel
                ..clear()
                ..add(i);
            }
          }
        }),
        onLongPress: () => setState(() {
          if (!_collage) {
            _toggleSel(i);
            if (i >= 0) _photo = i;
          }
        }),
        child: Stack(children: [
        Container(
          margin: const EdgeInsets.only(right: 6),
          width: 56,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: active ? Brand.orange : Colors.transparent, width: 3),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: f == null
                ? const ColoredBox(
                    color: Color(0xFF2E6B3F), child: Center(child: Icon(Icons.hide_image, color: Colors.white)))
                : Image.file(f, fit: BoxFit.cover, cacheWidth: 160),
          ),
        ),
        if (num >= 0 && (_collage || _sel.length > 1))
          Positioned(
            right: 10,
            top: 4,
            child: CircleAvatar(
              radius: 10,
              backgroundColor: Brand.orange,
              child: Text('${num + 1}', style: const TextStyle(fontSize: 11, color: Colors.white)),
            ),
          ),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  final File? photo;
  final List<File> collage;
  final String title, subtitle, text;
  final List<String> facts;
  final String sticker;
  final Color color;
  final double size;
  final bool brand;
  final Alignment block, stickerPos;
  final ValueChanged<Alignment> onMoveBlock, onMoveSticker;

  const _Card({
    this.photo,
    this.collage = const [],
    required this.title,
    required this.subtitle,
    required this.facts,
    required this.text,
    this.sticker = '',
    required this.color,
    required this.size,
    required this.brand,
    required this.block,
    required this.stickerPos,
    required this.onMoveBlock,
    required this.onMoveSticker,
  });

  static Widget _img(File f) => Image.file(f, fit: BoxFit.cover, width: double.infinity, height: double.infinity);

  /// 2 = übereinander, 3 = gross oben + 2 unten, 4 = Raster
  static Widget _collageView(List<File> p, double gap) {
    Widget col(List<Widget> c) => Column(children: [
          for (var i = 0; i < c.length; i++) ...[if (i > 0) SizedBox(height: gap), Expanded(child: c[i])]
        ]);
    Widget row(List<Widget> c) => Row(children: [
          for (var i = 0; i < c.length; i++) ...[if (i > 0) SizedBox(width: gap), Expanded(child: c[i])]
        ]);
    return ColoredBox(
      color: Colors.white,
      child: switch (p.length) {
        2 => col([_img(p[0]), _img(p[1])]),
        3 => col([_img(p[0]), row([_img(p[1]), _img(p[2])])]),
        _ => col([row([_img(p[0]), _img(p[1])]), row([_img(p[2]), _img(p[3])])]),
      },
    );
  }

  Alignment _move(Alignment a, Offset d, Size s) => Alignment(
        (a.x + d.dx / (s.width / 2)).clamp(-1.0, 1.0),
        (a.y + d.dy / (s.height / 2)).clamp(-1.0, 1.0),
      );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final u = c.maxWidth / 360; // Skalierung
      final s = Size(c.maxWidth, c.maxHeight);
      final dark = color.computeLuminance() < 0.2;
      return ClipRRect(
        borderRadius: BorderRadius.circular(12 * u),
        child: Stack(fit: StackFit.expand, children: [
          if (collage.length >= 2)
            _collageView(collage, 3 * u)
          else if (photo != null)
            Image.file(photo!, fit: BoxFit.cover)
          else
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF1F2A30), Color(0xFF2E6B3F)],
                ),
              ),
            ),
          // Abdunkeln dort, wo der Text steht (oben, Mitte oder unten)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: dark
                    ? const [Color(0x00FFFFFF), Color(0x00FFFFFF)]
                    : block.y < -0.3
                        ? const [Color(0xAA000000), Color(0x00000000), Color(0x00000000)]
                        : block.y > 0.3
                            ? const [Color(0x00000000), Color(0x00000000), Color(0xCC000000)]
                            : const [Color(0x22000000), Color(0x66000000), Color(0x22000000)],
              ),
            ),
          ),
          Align(
            alignment: block,
            child: GestureDetector(
              onPanUpdate: (d) => onMoveBlock(_move(block, d.delta, s)),
              child: Padding(
                padding: EdgeInsets.all(22 * u),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: block.x > 0.3
                      ? CrossAxisAlignment.end
                      : block.x < -0.3
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                  children: [
                    if (subtitle.isNotEmpty)
                      Container(
                        margin: EdgeInsets.only(bottom: 8 * u),
                        padding: EdgeInsets.symmetric(horizontal: 8 * u, vertical: 3 * u),
                        color: Brand.orange,
                        child: Text(subtitle.toUpperCase(),
                            style: Brand.kicker(size: 11 * u).copyWith(color: Colors.white)),
                      ),
                    if (title.trim().isNotEmpty)
                      Text(title,
                          textAlign: block.x > 0.3
                              ? TextAlign.right
                              : block.x < -0.3
                                  ? TextAlign.left
                                  : TextAlign.center,
                          style: Brand.headline(size * u, color: color).copyWith(height: 1.05, shadows: [
                            if (!dark) Shadow(blurRadius: 8 * u, color: const Color(0x88000000)),
                          ])),
                    if (text.trim().isNotEmpty) ...[
                      SizedBox(height: 10 * u),
                      Text(text.trim(),
                          maxLines: 8,
                          overflow: TextOverflow.ellipsis,
                          textAlign: block.x.abs() <= 0.3 ? TextAlign.center : TextAlign.start,
                          style: TextStyle(
                              color: dark ? color : Colors.white,
                              fontSize: 14 * u,
                              height: 1.35,
                              shadows: const [Shadow(blurRadius: 6, color: Color(0x99000000))])),
                    ],
                    if (facts.isNotEmpty) ...[
                      SizedBox(height: 14 * u),
                      Wrap(
                        spacing: 8 * u,
                        runSpacing: 8 * u,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final f in facts)
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 10 * u, vertical: 5 * u),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(20 * u),
                              ),
                              child: Text(f,
                                  style: TextStyle(color: Colors.white, fontSize: 13 * u, fontWeight: FontWeight.w600)),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (brand)
            Positioned(
              left: 0,
              right: 0,
              bottom: 12 * u,
              child: Center(child: Text('HOWEVERTO.ME', style: Brand.kicker(size: 12 * u))),
            ),
          if (sticker.isNotEmpty)
            Align(
              alignment: stickerPos,
              child: GestureDetector(
                onPanUpdate: (d) => onMoveSticker(_move(stickerPos, d.delta, s)),
                child: Padding(
                  padding: EdgeInsets.all(12 * u),
                  child: Sticker(sticker, size: 92 * u),
                ),
              ),
            ),
        ]),
      );
    });
  }
}
