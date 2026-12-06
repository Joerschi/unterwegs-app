import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models.dart';

/// Karte mit Route, Fotos und optional aktuellem Standort.
/// Grundkarte: swisstopo (Landeskarte) oder OpenStreetMap.
class TourMap extends StatefulWidget {
  final List<TrackPoint> points;
  final List<TourPhoto> photos;
  final LatLng? current;
  final bool follow;
  final void Function(TourPhoto photo)? onPhotoTap;

  const TourMap({
    super.key,
    required this.points,
    this.photos = const [],
    this.current,
    this.follow = false,
    this.onPhotoTap,
  });

  @override
  State<TourMap> createState() => _TourMapState();
}

class _TourMapState extends State<TourMap> {
  final _controller = MapController();
  bool _swisstopo = true;
  bool _ready = false;

  static const _swissUrl =
      'https://wmts.geo.admin.ch/1.0.0/ch.swisstopo.pixelkarte-farbe/default/current/3857/{z}/{x}/{y}.jpeg';
  static const _osmUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  List<List<LatLng>> get _segments {
    final segs = <List<LatLng>>[];
    for (final p in widget.points) {
      if (segs.isEmpty || p.newSegment) segs.add([]);
      segs.last.add(LatLng(p.lat, p.lon));
    }
    return segs;
  }

  @override
  void didUpdateWidget(TourMap old) {
    super.didUpdateWidget(old);
    final c = widget.current;
    if (widget.follow && _ready && c != null) {
      _controller.move(c, _controller.camera.zoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.points.map((p) => LatLng(p.lat, p.lon)).toList();
    final center = widget.current ??
        (all.isNotEmpty ? all.last : const LatLng(46.8, 8.2)); // Schweiz
    final fit = all.length >= 2 && !widget.follow
        ? CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(all),
            padding: const EdgeInsets.all(36),
          )
        : null;
    final color = Theme.of(context).colorScheme.primary;

    return Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: center,
            initialZoom: widget.current != null || all.isNotEmpty ? 15 : 7.5,
            initialCameraFit: fit,
            onMapReady: () => _ready = true,
          ),
          children: [
            TileLayer(
              urlTemplate: _swisstopo ? _swissUrl : _osmUrl,
              userAgentPackageName: 'me.howeverto.unterwegs',
              maxNativeZoom: _swisstopo ? 18 : 19,
            ),
            PolylineLayer(
              polylines: [
                for (final s in _segments)
                  Polyline(points: s, strokeWidth: 5, color: const Color(0xFFFF6138)),
              ],
            ),
            MarkerLayer(
              markers: [
                if (all.isNotEmpty)
                  Marker(
                    point: all.first,
                    width: 22,
                    height: 22,
                    child: _dot(Colors.green.shade700),
                  ),
                if (all.length > 1 && widget.current == null)
                  Marker(
                    point: all.last,
                    width: 22,
                    height: 22,
                    child: _dot(Colors.black87),
                  ),
                for (final p in widget.photos)
                  if (p.lat != null && p.lon != null)
                    Marker(
                      point: LatLng(p.lat!, p.lon!),
                      width: 40,
                      height: 40,
                      child: GestureDetector(
                        onTap: () => widget.onPhotoTap?.call(p),
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.white, width: 2),
                            borderRadius: BorderRadius.circular(6),
                            boxShadow: const [
                              BoxShadow(blurRadius: 3, color: Colors.black38)
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Image.file(File(p.path),
                                fit: BoxFit.cover, cacheWidth: 120),
                          ),
                        ),
                      ),
                    ),
                if (widget.current != null)
                  Marker(
                    point: widget.current!,
                    width: 24,
                    height: 24,
                    child: _dot(color, size: 24),
                  ),
              ],
            ),
            RichAttributionWidget(
              attributions: [
                TextSourceAttribution(
                    _swisstopo ? '© swisstopo' : '© OpenStreetMap-Mitwirkende'),
              ],
            ),
          ],
        ),
        Positioned(
          top: 8,
          right: 8,
          child: Material(
            color: Colors.white,
            elevation: 2,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _swisstopo = !_swisstopo),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Text(_swisstopo ? 'swisstopo' : 'OSM',
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, color: Colors.black87)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _dot(Color c, {double size = 22}) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: c,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black38)],
        ),
      );
}
