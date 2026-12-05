import 'dart:io';

import 'package:flutter/services.dart';

import '../models/track.dart';

/// Talks to the small native module in MainActivity.kt / AppDelegate.swift.
/// Android: MediaStore. iOS: MPMediaQuery (non-DRM) + AVAsset for imports.
class MediaScanner {
  static const _ch = MethodChannel('lulama/media');
  static const _power = EventChannel('lulama/power');
  static const _powerState = EventChannel('lulama/powerstate');

  Future<List<Track>> scan({required int minDurationMs}) async {
    final rows = await _ch.invokeListMethod<Map<dynamic, dynamic>>('scan', {'minDurationMs': minDurationMs});
    return (rows ?? const []).map(Track.fromScan).toList();
  }

  /// JPEG/PNG bytes of the cover, or null when the song has none.
  Future<Uint8List?> artwork({required int trackId, required int albumId, String? uri, String? path, int size = 512}) =>
      _ch.invokeMethod<Uint8List>('artwork', {
        'trackId': trackId,
        'albumId': albumId,
        'uri': uri,
        'path': path,
        'size': size,
      });

  /// Reads tags from an imported file (title, artist, album, duration).
  Future<Map<dynamic, dynamic>?> readTags(String path) => _ch.invokeMapMethod('readTags', {'path': path});

  /// Android only: whether the phone is charging now.
  Future<bool> isCharging() async {
    if (!Platform.isAndroid) return false;
    return await _ch.invokeMethod<bool>('isCharging') ?? false;
  }

  /// Android only: can the playback notification show? False when
  /// notifications are off for LULAMA (permission, or the phone's own
  /// per-app switch) or the "Music playback" channel is turned off.
  Future<bool> notificationsOn() async {
    if (!Platform.isAndroid) return true;
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('notificationState');
      return (m?['enabled'] as bool? ?? true) && (m?['channel'] as bool? ?? true);
    } on PlatformException {
      return true;
    } on MissingPluginException {
      return true;
    }
  }

  /// Opens LULAMA's notification settings page.
  Future<void> openNotificationSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _ch.invokeMethod('openNotificationSettings');
    } catch (_) {}
  }

  /// Android only: true when the phone lets LULAMA run unrestricted in
  /// the background (exempt from battery optimisation).
  Future<bool> batteryExempt() async {
    if (!Platform.isAndroid) return true;
    try {
      return await _ch.invokeMethod<bool>('batteryExempt') ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Opens the phone's battery-optimisation list. LULAMA can't ask for the
  /// exemption itself: Google Play doesn't allow that for music players.
  Future<void> openBatterySettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _ch.invokeMethod('openBatterySettings');
    } catch (_) {}
  }

  /// Opens the email app with a new message. False when there is none.
  Future<bool> sendEmail(String to, String subject) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _ch.invokeMethod<bool>('sendEmail', {'to': to, 'subject': subject}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Android only: Battery Saver, battery level and charging, now and on
  /// every change (repeats removed).
  Stream<PowerState> powerState() {
    if (!Platform.isAndroid) return const Stream.empty();
    return _powerState.receiveBroadcastStream().map((e) {
      final m = e as Map;
      return PowerState(
        saver: m['saver'] == true,
        level: (m['level'] as num?)?.toInt() ?? -1,
        charging: m['charging'] == true,
      );
    }).distinct();
  }

  /// Android only: emits true when power is connected, false when removed.
  Stream<bool> powerEvents() =>
      Platform.isAndroid ? _power.receiveBroadcastStream().map((e) => e == true) : const Stream.empty();

  /// Android only: switches the launcher icon between bundled aliases.
  Future<bool> setLauncherIcon(String name) async {
    if (!Platform.isAndroid) return false;
    return await _ch.invokeMethod<bool>('setIcon', {'name': name}) ?? false;
  }
}

/// The phone's power situation.
class PowerState {
  const PowerState({this.saver = false, this.level = -1, this.charging = false});

  /// Battery Saver is on.
  final bool saver;

  /// Battery percentage, or -1 when unknown.
  final int level;
  final bool charging;

  @override
  bool operator ==(Object other) =>
      other is PowerState && other.saver == saver && other.level == level && other.charging == charging;

  @override
  int get hashCode => Object.hash(saver, level, charging);
}
