import 'package:image_picker/image_picker.dart';

import 'models.dart';
import 'storage.dart';
import 'tracker.dart';

/// Nimmt ein Foto auf (oder wählt eines aus der Galerie) und hängt es an die Tour.
Future<TourPhoto?> addPhoto(Tour tour, {bool fromGallery = false}) async {
  final picked = await ImagePicker().pickImage(
    source: fromGallery ? ImageSource.gallery : ImageSource.camera,
    maxWidth: 2400,
    maxHeight: 2400,
    imageQuality: 85,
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
