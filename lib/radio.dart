import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ein Sender von sunshine live (Adresse: stream.sunshine-live.de/<slug>/<qualität>/…)
class RadioStation {
  final String slug, name;
  const RadioStation(this.slug, this.name);
}

const radioStations = <RadioStation>[
  RadioStation('live', 'Radio sunshine live'),
  RadioStation('schweiz', 'sunshine live Schweiz'),
  RadioStation('techno', 'Techno'),
  RadioStation('house', 'House'),
  RadioStation('classics', 'Classics'),
  RadioStation('90er', '90s'),
  RadioStation('2000er', '2000s'),
  RadioStation('edm', 'EDM'),
  RadioStation('trance', 'Trance'),
  RadioStation('dnb', 'Drum & Bass'),
  RadioStation('festival', 'Festival'),
  RadioStation('charts', 'Charts'),
];

/// Qualität: 192 kbps (beste), 128 kbps, AAC 64 kbps (spart Daten, ~30 MB/Std.)
const radioQualities = <String, String>{
  'mp3-192': 'Beste (192 kbps, ~85 MB/Std.)',
  'mp3-128': 'Mittel (128 kbps, ~55 MB/Std.)',
  'aac-64': 'Sparsam (64 kbps, ~30 MB/Std.)',
};

/// Eingebautes Radio: spielt den Stream direkt in der App, auch bei gesperrtem Bildschirm,
/// mit Play/Stop in der Benachrichtigung. Verbindet sich nach Funklöchern selbst neu.
class UwRadio {
  UwRadio._();
  static final UwRadio instance = UwRadio._();

  static Future<void> init() async {
    try {
      await JustAudioBackground.init(
        androidNotificationChannelId: 'me.howeverto.unterwegs.radio',
        androidNotificationChannelName: 'Radio',
        androidNotificationOngoing: true,
      );
    } catch (e) {
      debugPrint('Radio-Init: $e');
    }
  }

  AudioPlayer? _player;
  bool _wanted = false;
  int _retry = 0;
  Timer? _retryTimer;
  StreamSubscription? _subState, _subIcy;

  /// läuft gerade / Verbindung wird aufgebaut / Titel aus dem Stream
  final playing = ValueNotifier<bool>(false);
  final connecting = ValueNotifier<bool>(false);
  final nowPlaying = ValueNotifier<String?>(null);
  String stationName = '';

  // ---- Einstellungen ----
  static Future<SharedPreferences> get _p => SharedPreferences.getInstance();
  static Future<bool> enabled() async => (await _p).getBool('radioOn') ?? false;
  static Future<void> setEnabled(bool v) async => (await _p).setBool('radioOn', v);
  static Future<String> station() async => (await _p).getString('radioStation') ?? 'live';
  static Future<void> setStation(String v) async => (await _p).setString('radioStation', v);
  static Future<String> quality() async => (await _p).getString('radioQuality') ?? 'mp3-192';
  static Future<void> setQuality(String v) async => (await _p).setString('radioQuality', v);
  static Future<String> customUrl() async => (await _p).getString('radioUrl') ?? '';
  static Future<void> setCustomUrl(String v) async => (await _p).setString('radioUrl', v.trim());

  static String urlFor(String slug, String q) => 'https://stream.sunshine-live.de/$slug/$q/stream.sunshine-live.de/';

  static String nameFor(String slug) =>
      radioStations.where((s) => s.slug == slug).map((s) => s.name).firstOrNull ?? 'Radio';

  Future<(String url, String name)> _source() async {
    final custom = await customUrl();
    if (custom.startsWith('http')) return (custom, 'Eigener Sender');
    final s = await station();
    return (urlFor(s, await quality()), nameFor(s));
  }

  AudioPlayer _ensure() {
    final p = _player ??= AudioPlayer();
    _subState ??= p.playerStateStream.listen((st) {
      playing.value = st.playing && st.processingState == ProcessingState.ready;
      connecting.value = _wanted &&
          (st.processingState == ProcessingState.loading || st.processingState == ProcessingState.buffering);
      if (st.processingState == ProcessingState.ready) _retry = 0;
      // Livestream „zu Ende“ heisst: Verbindung weg → neu verbinden
      if (_wanted && st.processingState == ProcessingState.completed) _reconnect();
    }, onError: (_) => _reconnect());
    _subIcy ??= p.icyMetadataStream.listen((m) {
      final t = m?.info?.title?.trim();
      if (t != null && t.isNotEmpty) nowPlaying.value = t;
    });
    return p;
  }

  Future<void> play() async {
    _wanted = true;
    _retryTimer?.cancel();
    final p = _ensure();
    final (url, name) = await _source();
    stationName = name;
    nowPlaying.value = null;
    connecting.value = true;
    try {
      await p.setAudioSource(AudioSource.uri(
        Uri.parse(url),
        tag: MediaItem(id: url, title: name, album: 'Unterwegs', artist: 'Live'),
      ));
      p.play(); // nicht awaiten: endet erst beim Stoppen
    } catch (e) {
      debugPrint('Radio: $e');
      _reconnect();
    }
  }

  void _reconnect() {
    if (!_wanted) return;
    _retryTimer?.cancel();
    connecting.value = true;
    // 2, 4, 8 … höchstens 30 s warten (Tunnel, Funkloch am Pass)
    const steps = [2, 4, 8, 16, 30];
    final wait = Duration(seconds: steps[_retry < 4 ? _retry : 4]);
    _retry++;
    _retryTimer = Timer(wait, () {
      if (_wanted) play();
    });
  }

  Future<void> stop() async {
    _wanted = false;
    _retryTimer?.cancel();
    connecting.value = false;
    playing.value = false;
    try {
      await _player?.stop();
    } catch (_) {}
  }

  Future<void> toggle() async => (_wanted || playing.value) ? stop() : play();

  bool get active => _wanted;
}
