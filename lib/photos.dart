import 'package:image_picker/image_picker.dart';
import 'package:photo_manager/photo_manager.dart' as pm;

import 'gallery.dart';

import 'models.dart';
import 'storage.dart';
import 'tracker.dart';

/// Nimmt ein Foto auf (oder wählt eines aus der Galerie) und hängt es an die Tour.
Future<TourPhoto?> addPhoto(Tour tour, {bool fromGallery = false}) async {
  final picked = await ImagePicker().pickImage(
    source: fromGallery ? ImageSource.gallery : ImageSource.camera,
    maxWidth: 2500,
    maxHeight: 2500,
    imageQuality: 88,
  );
  if (picked == null) return null;
  final path = await TourStore.instance.importPhoto(picked.path, tour.id);

  double? lat, lon;
  if (!fromGallery) {
    final pos = await Tracker.instance.currentPosition();
    lat = pos?.latitude;
    lon = pos?.longitude;
  }
  if (lat == null && tour.points.isNotEmpty && !fromGallery) {
    lat = tour.points.last.lat;
    lon = tour.points.last.lon;
  }
  final photo = TourPhoto(path: path, lat: lat, lon: lon, time: DateTime.now());
  tour.photos.add(photo);
  await TourStore.instance.save(tour);
  return photo;
}

/// Längste Seite der Foto-Kopien in der App (Webseite bekommt max. 2000 px)
const maxPhotoSide = 2500;

/// Galerie-Foto als verkleinerte Kopie (max. 2500 px, JPEG) in den App-Speicher legen.
/// Kleinere Fotos werden unverändert kopiert.
Future<String?> importAssetScaled(pm.AssetEntity a, String tourId) async {
  final w = a.orientatedWidth, h = a.orientatedHeight;
  if (w > maxPhotoSide || h > maxPhotoSide) {
    final scale = maxPhotoSide / (w > h ? w : h);
    final tw = (w * scale).round(), th = (h * scale).round();
    try {
      final bytes = await a.thumbnailDataWithSize(
        pm.ThumbnailSize(tw, th),
        format: pm.ThumbnailFormat.jpeg,
        quality: 88,
      );
      if (bytes != null && bytes.length > 1000) {
        return await TourStore.instance.savePhotoBytes(bytes, tourId);
      }
    } catch (_) {}
  }
  final f = await a.file;
  if (f == null) return null;
  return TourStore.instance.importPhoto(f.path, tourId);
}

/// Übernimmt Galerie-Fotos in die Tour – mit Standort aus den Foto-Daten,
/// sonst dem nächstgelegenen Routenpunkt nach Aufnahmezeit.
Future<int> addGalleryPhotos(Tour tour, List<pm.AssetEntity> assets) async {
  var n = 0;
  for (final a in assets) {
    final path = await importAssetScaled(a, tour.id);
    if (path == null) continue;
    final time = a.createDateTime;
    double? lat, lon;
    final loc = await Gallery.location(a);
    if (loc != null) {
      (lat, lon) = loc;
    } else if (tour.points.isNotEmpty) {
      var best = tour.points.first;
      for (final p in tour.points) {
        if ((p.time.difference(time)).abs() < (best.time.difference(time)).abs()) best = p;
      }
      if ((best.time.difference(time)).abs() < const Duration(minutes: 10)) {
        lat = best.lat;
        lon = best.lon;
      }
    }
    tour.photos.add(TourPhoto(path: path, lat: lat, lon: lon, time: time));
    n++;
  }
  await TourStore.instance.save(tour);
  return n;
}
