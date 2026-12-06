import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../theme.dart';

/// Erzeugt ein Story-Bild (9:16) für WhatsApp-Status oder Instagram-Story
/// und öffnet das Teilen-Menü von Android.
class ShareCardScreen extends StatefulWidget {
  final String title;
  final String subtitle;
  final List<String> facts;
  final List<File> photos;
  final String text;
  final String sticker;

  const ShareCardScreen({
    super.key,
    required this.title,
    this.subtitle = '',
    this.facts = const [],
    this.photos = const [],
    this.text = '',
    this.sticker = '',
  });

  @override
  State<ShareCardScreen> createState() => _ShareCardScreenState();
}

class _ShareCardScreenState extends State<ShareCardScreen> {
  final _key = GlobalKey();
  int _photo = 0;
  bool _showText = false;
  late String _sticker = widget.sticker;
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/unterwegs-story-${DateTime.now().millisecondsSinceEpoch}.png');
      await f.writeAsBytes(bytes!.buffer.asUint8List());
      await Share.shareXFiles([XFile(f.path, mimeType: 'image/png')]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Teilen fehlgeschlagen: $e')));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photos.isEmpty ? null : widget.photos[_photo % widget.photos.length];
    return Scaffold(
      appBar: AppBar(title: const Text('Story-Bild')),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: RepaintBoundary(
                    key: _key,
                    child: _Card(
                      photo: photo,
                      title: widget.title,
                      subtitle: widget.subtitle,
                      facts: widget.facts,
                      text: _showText ? widget.text : '',
                      sticker: _sticker,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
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
              ],
            ),
          ),
          if (widget.text.trim().isNotEmpty)
            SwitchListTile(
              title: const Text('Text anzeigen'),
              value: _showText,
              onChanged: (v) => setState(() => _showText = v),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(children: [
                if (widget.photos.length > 1)
                  IconButton.filledTonal(
                    tooltip: 'Anderes Foto',
                    onPressed: () => setState(() => _photo++),
                    icon: const Icon(Icons.photo_library_outlined),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _share,
                    icon: const Icon(Icons.share),
                    label: const Text('Teilen (WhatsApp-Status, Instagram …)'),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final File? photo;
  final String title, subtitle, text;
  final List<String> facts;
  final String sticker;
  const _Card({this.photo, required this.title, required this.subtitle, required this.facts, required this.text, this.sticker = ''});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final u = c.maxWidth / 360; // Skalierung
      return ClipRRect(
        borderRadius: BorderRadius.circular(12 * u),
        child: Stack(fit: StackFit.expand, children: [
          if (photo != null)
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
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0x00000000), Color(0xCC000000)],
                stops: [0, 0.45, 1],
              ),
            ),
          ),
          if (sticker.isNotEmpty)
            Positioned(top: 18 * u, right: 18 * u, child: Sticker(sticker, size: 92 * u)),
          Padding(
            padding: EdgeInsets.all(22 * u),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Spacer(),
                if (subtitle.isNotEmpty)
                  Container(
                    margin: EdgeInsets.only(bottom: 8 * u),
                    padding: EdgeInsets.symmetric(horizontal: 8 * u, vertical: 3 * u),
                    color: Brand.orange,
                    child: Text(subtitle.toUpperCase(),
                        style: Brand.kicker(size: 11 * u).copyWith(color: Colors.white)),
                  ),
                Text(title.toUpperCase(), style: Brand.headline(30 * u, color: Colors.white).copyWith(height: 1.05)),
                if (text.trim().isNotEmpty) ...[
                  SizedBox(height: 10 * u),
                  Text(text.trim(),
                      maxLines: 6,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.white, fontSize: 14 * u, height: 1.35)),
                ],
                if (facts.isNotEmpty) ...[
                  SizedBox(height: 14 * u),
                  Wrap(
                    spacing: 8 * u,
                    runSpacing: 8 * u,
                    children: [
                      for (final f in facts)
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 10 * u, vertical: 5 * u),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20 * u),
                          ),
                          child: Text(f,
                              style: TextStyle(
                                  color: Colors.white, fontSize: 13 * u, fontWeight: FontWeight.w600)),
                        ),
                    ],
                  ),
                ],
                SizedBox(height: 16 * u),
                Text('HOWEVERTO.ME', style: Brand.kicker(size: 13 * u)),
              ],
            ),
          ),
        ]),
      );
    });
  }
}
