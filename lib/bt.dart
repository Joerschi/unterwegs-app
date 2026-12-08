import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bluetooth-Headset (z. B. im Helm): beim Verbinden Radio bzw. Moto-Tour starten.
class BtHeadset {
  static const _ch = MethodChannel('unterwegs/system');
  static const events = MethodChannel('unterwegs/bt');

  static Future<SharedPreferences> get _p => SharedPreferences.getInstance();

  /// Adresse des gewählten Geräts (null = aus)
  static Future<String?> device() async => (await _p).getString('btDevice');
  static Future<String?> deviceName() async => (await _p).getString('btDeviceName');
  static Future<void> setDevice(String? address, String? name) async {
    final p = await _p;
    if (address == null) {
      await p.remove('btDevice');
      await p.remove('btDeviceName');
    } else {
      await p.setString('btDevice', address);
      await p.setString('btDeviceName', name ?? address);
    }
  }

  /// 'radio' oder 'moto'
  static Future<String> action() async => (await _p).getString('btAction') ?? 'radio';
  static Future<void> setAction(String a) async => (await _p).setString('btAction', a);

  /// fragt (falls nötig) nach der Bluetooth-Erlaubnis; true = erlaubt
  static Future<bool> permission() async {
    try {
      return (await _ch.invokeMethod('btPermission')) == true;
    } catch (_) {
      return false;
    }
  }

  /// gekoppelte Geräte: [{address, name}]
  static Future<List<Map<String, String>>> bonded() async {
    try {
      final r = await _ch.invokeMethod<List<dynamic>>('btDevices') ?? [];
      return [for (final m in r.cast<Map>()) m.map((k, v) => MapEntry(k.toString(), v.toString()))];
    } catch (_) {
      return [];
    }
  }
}
