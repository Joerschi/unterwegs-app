import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'models.dart';
import 'home_widget_sync.dart';
import 'storage.dart';

/// Zeichnet die Route auf – läuft als Vordergrund-Dienst weiter,
/// auch wenn der Bildschirm aus ist.
class Tracker extends ChangeNotifier {
  Tracker._();
  static final instance = Tracker._();

  Tour? tour;
  bool recording = false;
  bool paused = false;
  Position? lastPosition;
  String? lastError;

  StreamSubscription<Position>? _sub;
  bool _segmentBreak = false;
  int _unsaved = 0;

  bool get active => recording;

  static Future<String?> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return 'Der Standort (GPS) ist ausgeschaltet. Bitte in den Schnelleinstellungen einschalten.';
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    if (p == LocationPermission.denied) {
      return 'Ohne Standortfreigabe kann die App keine Route aufzeichnen.';
    }
    if (p == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      return 'Der Standort ist für die App gesperrt. Bitte in den App-Einstellungen erlauben.';
    }
    return null;
  }

  LocationSettings get _settings => AndroidSettings(
        accuracy: LocationAccuracy.best,
        // Motorrad: etwas seltener (spart Akku, Strecke bleibt bei Tempo trotzdem genau)
        distanceFilter: tour?.mapType == 'moto' ? 15 : 5,
        intervalDuration: Duration(seconds: tour?.mapType == 'moto' ? 2 : 3),
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: 'Unterwegs zeichnet auf',
          notificationText: tour?.mapType == 'moto'
              ? 'Deine Motorrad-Tour wird aufgezeichnet.'
              : 'Deine Tour wird aufgezeichnet.',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );

  /// Startet (oder setzt fort) die Aufzeichnung. Gibt bei Problemen
  /// eine Fehlermeldung zurück.
  Future<String?> start(Tour t) async {
    final err = await ensurePermission();
    if (err != null) return err;
    tour = t;
    recording = true;
    paused = false;
    _segmentBreak = t.points.isNotEmpty;
    lastError = null;
    await _sub?.cancel();
    TourWidget.update(recording: true, tour: t);
    _sub = Geolocator.getPositionStream(locationSettings: _settings).listen(
      _onPosition,
      onError: (Object e) {
        lastError = 'GPS-Fehler: $e';
        notifyListeners();
      },
    );
    notifyListeners();
    return null;
  }

  void _onPosition(Position p) {
    lastPosition = p;
    final t = tour;
    if (t == null || paused) {
      notifyListeners();
      return;
    }
    // ungenaue Punkte verwerfen
    if (p.accuracy > 35) {
      notifyListeners();
      return;
    }
    if (t.points.isNotEmpty && !_segmentBreak) {
      final last = t.points.last;
      if (haversine(last.lat, last.lon, p.latitude, p.longitude) < 3) {
        notifyListeners();
        return;
      }
    }
    t.points.add(TrackPoint(
      lat: p.latitude,
      lon: p.longitude,
      ele: p.altitude,
      time: p.timestamp,
      acc: p.accuracy,
      newSegment: _segmentBreak,
    ));
    _segmentBreak = false;
    if (++_unsaved >= 10) {
      _unsaved = 0;
      TourStore.instance.save(t);
      TourWidget.update(recording: true, tour: t);
    }
    notifyListeners();
  }

  void pause() {
    paused = true;
    _segmentBreak = true;
    if (tour != null) TourStore.instance.save(tour!);
    TourWidget.update(recording: true, paused: true, tour: tour);
    notifyListeners();
  }

  void resume() {
    paused = false;
    TourWidget.update(recording: true, tour: tour);
    notifyListeners();
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    recording = false;
    paused = false;
    if (tour != null) await TourStore.instance.save(tour!);
    TourWidget.update(recording: false);
    notifyListeners();
  }

  /// Aktueller Standort für Fotos (falls gerade keiner bekannt ist).
  Future<Position?> currentPosition() async {
    final lp = lastPosition;
    if (lp != null &&
        DateTime.now().difference(lp.timestamp) < const Duration(minutes: 2)) {
      return lp;
    }
    try {
      if (await ensurePermission() != null) return null;
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {
      return lp;
    }
  }
}
