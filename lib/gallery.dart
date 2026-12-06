import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart' as pm;

/// Zugriff auf die Galerie des Handys.
class Gallery {
  static Future<bool> ensureAccess() async {
    final ps = await pm.PhotoManager.requestPermissionExtend();
    return ps.hasAccess;
  }

  /// Alle Fotos eines Tages, ältestes zuerst.
  static Future<List<pm.AssetEntity>> photosOfDay(DateTime day, {DateTime? from, DateTime? to}) async {
    final start = from ?? DateTime(day.year, day.month, day.day);
    final end = to ?? DateTime(day.year, day.month, day.day).add(const Duration(days: 1)).subtract(const Duration(milliseconds: 1));
    final filter = pm.FilterOptionGroup(
      createTimeCond: pm.DateTimeCond(min: start, max: end),
      orders: [pm.OrderOption(type: pm.OrderOptionType.createDate, asc: true)],
    );
    final paths = await pm.PhotoManager.getAssetPathList(
      type: pm.RequestType.image,
      onlyAll: true,
      filterOption: filter,
    );
    if (paths.isEmpty) return [];
    final count = await paths.first.assetCountAsync;
    if (count == 0) return [];
    return paths.first.getAssetListRange(start: 0, end: count);
  }

  static Future<pm.AssetEntity?> byId(String id) => pm.AssetEntity.fromId(id);

  static final Map<String, Uint8List?> _thumbCache = {};

  static Future<Uint8List?> thumb(String id, {int size = 300}) async {
    final key = '$id@$size';
    if (_thumbCache.containsKey(key)) return _thumbCache[key];
    final a = await byId(id);
    final data = await a?.thumbnailDataWithSize(pm.ThumbnailSize.square(size));
    _thumbCache[key] = data;
    return data;
  }

  static Future<File?> file(String id) async => (await byId(id))?.file;

  /// Standort aus den Foto-Daten (EXIF), falls vorhanden.
  static Future<(double, double)?> location(pm.AssetEntity a) async {
    try {
      final ll = await a.latlngAsync();
      if (ll == null) return null;
      final lat = ll.latitude ?? 0, lon = ll.longitude ?? 0;
      if (lat == 0 && lon == 0) return null;
      return (lat, lon);
    } catch (_) {
      return null;
    }
  }
}

/// Vorschaubild für ein Galerie-Foto oder eine Datei.
class PhotoThumb extends StatelessWidget {
  final String? assetId;
  final String? path;
  final double size;
  final BoxFit fit;
  const PhotoThumb({super.key, this.assetId, this.path, this.size = 96, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.image_not_supported_outlined),
    );
    if (path != null) {
      return Image.file(File(path!),
          width: size, height: size, fit: fit, cacheWidth: (size * 3).round(),
          errorBuilder: (_, __, ___) => placeholder);
    }
    if (assetId == null) return placeholder;
    return FutureBuilder<Uint8List?>(
      future: Gallery.thumb(assetId!, size: size > 200 ? 800 : 300),
      builder: (context, snap) {
        final d = snap.data;
        if (d == null) {
          return snap.connectionState == ConnectionState.done
              ? placeholder
              : SizedBox(width: size, height: size);
        }
        return Image.memory(d, width: size, height: size, fit: fit, gaplessPlayback: true);
      },
    );
  }
}

/// Wählt Fotos eines Tages aus der Galerie aus (mit Blättern zu anderen Tagen).
class DayPhotoPicker extends StatefulWidget {
  final DateTime day;
  final Set<String> alreadySelected;

  /// Optional: nur Fotos in diesem Zeitraum (z. B. während der Tour)
  final DateTime? from;
  final DateTime? to;
  const DayPhotoPicker({super.key, required this.day, this.alreadySelected = const {}, this.from, this.to});

  static Future<List<pm.AssetEntity>?> show(BuildContext context, DateTime day,
      {Set<String> already = const {}, DateTime? from, DateTime? to}) async {
    if (!await Gallery.ensureAccess()) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Kein Zugriff auf die Galerie. Bitte in den App-Einstellungen erlauben.')));
      }
      pm.PhotoManager.openSetting();
      return null;
    }
    if (!context.mounted) return null;
    return Navigator.of(context).push<List<pm.AssetEntity>>(MaterialPageRoute(
        builder: (_) => DayPhotoPicker(day: day, alreadySelected: already, from: from, to: to)));
  }

  @override
  State<DayPhotoPicker> createState() => _DayPhotoPickerState();
}

class _DayPhotoPickerState extends State<DayPhotoPicker> {
  late DateTime _day = widget.day;
  late bool _onlyTour = widget.from != null && widget.to != null;
  List<pm.AssetEntity> _assets = [];
  final Map<String, pm.AssetEntity> _selected = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final a = _onlyTour
        ? await Gallery.photosOfDay(_day, from: widget.from, to: widget.to)
        : await Gallery.photosOfDay(_day);
    if (!mounted) return;
    setState(() {
      _assets = a;
      _loading = false;
    });
  }

  void _shift(int days) {
    _day = _day.add(Duration(days: days));
    _onlyTour = false;
    _load();
  }

  String _hm(DateTime d) => '${d.hour}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final d = _day;
    return Scaffold(
      appBar: AppBar(
        title: Text('${d.day}.${d.month}.${d.year}'),
        actions: [
          IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
          IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
        ],
      ),
      floatingActionButton: _selected.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Navigator.pop(context, _selected.values.toList()),
              icon: const Icon(Icons.check),
              label: Text('${_selected.length} übernehmen'),
            ),
      body: Column(children: [
        if (widget.from != null && widget.to != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Wrap(spacing: 8, children: [
              ChoiceChip(
                label: Text('Während der Tour (${_hm(widget.from!)}–${_hm(widget.to!)})'),
                selected: _onlyTour,
                onSelected: (_) {
                  setState(() {
                    _onlyTour = true;
                    _day = widget.day;
                  });
                  _load();
                },
              ),
              ChoiceChip(
                label: const Text('Ganzer Tag'),
                selected: !_onlyTour,
                onSelected: (_) {
                  setState(() => _onlyTour = false);
                  _load();
                },
              ),
            ]),
          ),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _assets.isEmpty
              ? Center(child: Text(_onlyTour ? 'Keine Fotos während der Tour.\nTipp: „Ganzer Tag“ wählen.' : 'Keine Fotos an diesem Tag.', textAlign: TextAlign.center))
              : GridView.builder(
                  padding: const EdgeInsets.all(4),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3, mainAxisSpacing: 4, crossAxisSpacing: 4),
                  itemCount: _assets.length,
                  itemBuilder: (_, i) {
                    final a = _assets[i];
                    final sel = _selected.containsKey(a.id);
                    final had = widget.alreadySelected.contains(a.id);
                    return GestureDetector(
                      onTap: had
                          ? null
                          : () => setState(() {
                                if (sel) {
                                  _selected.remove(a.id);
                                } else {
                                  _selected[a.id] = a;
                                }
                              }),
                      child: Stack(fit: StackFit.expand, children: [
                        PhotoThumb(assetId: a.id, size: 130),
                        if (had) Container(color: Colors.black45),
                        if (sel || had)
                          Positioned(
                            right: 6,
                            top: 6,
                            child: Icon(Icons.check_circle,
                                color: had ? Colors.white70 : Theme.of(context).colorScheme.primary),
                          ),
                      ]),
                    );
                  },
                )),
      ]),
    );
  }
}
