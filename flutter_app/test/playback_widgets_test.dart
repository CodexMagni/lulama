import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/logic/crossfade.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/features/widgets/widget_sync.dart';

void main() {
  group('crossfade timing', () {
    const song = Duration(minutes: 4);
    bool due({int s = 6, bool playing = true, bool one = false, bool next = true, Duration? dur = song, required Duration pos}) =>
        crossfadeDue(seconds: s, playing: playing, repeatOne: one, hasNext: next, duration: dur, position: pos);

    test('starts inside the last N seconds only', () {
      expect(due(pos: song - const Duration(seconds: 7)), isFalse);
      expect(due(pos: song - const Duration(seconds: 6)), isTrue);
      expect(due(pos: song - const Duration(seconds: 2)), isTrue);
      expect(due(pos: song - const Duration(milliseconds: 500)), isFalse); // too late
    });

    test('off = gapless only; never when paused, Repeat one or last song', () {
      final near = song - const Duration(seconds: 3);
      expect(due(s: 0, pos: near), isFalse);
      expect(due(playing: false, pos: near), isFalse);
      expect(due(one: true, pos: near), isFalse);
      expect(due(next: false, pos: near), isFalse);
      expect(due(dur: null, pos: near), isFalse);
    });

    test('short tracks (< 2 × fade + 5 s) play through gaplessly', () {
      const short = Duration(seconds: 16); // 2×6+5 = 17
      expect(due(dur: short, pos: short - const Duration(seconds: 3)), isFalse);
      const ok = Duration(seconds: 17);
      expect(due(dur: ok, pos: ok - const Duration(seconds: 3)), isTrue);
    });

    test('equal-power gains: ends are clean, loudness stays even', () {
      expect(crossfadeGains(0), (0.0, 1.0));
      final (i1, o1) = crossfadeGains(1);
      expect(i1, closeTo(1, 1e-9));
      expect(o1, closeTo(0, 1e-9));
      for (final f in [0.1, 0.25, 0.5, 0.8]) {
        final (i, o) = crossfadeGains(f);
        expect(i * i + o * o, closeTo(1, 1e-9));
      }
      expect(crossfadeGains(-1), (0.0, 1.0)); // clamped
    });
  });

  group('widget colours', () {
    const s = AppSettings();
    const glow = Color(0xFF1558C9);

    test('artwork style darkens the song colour and follows opacity', () {
      final c = widgetColours(s, glow);
      expect(c.bg, isNot(glow.toARGB32()));
      expect(c.fg, 0xFFFFFFFF);
      expect(c.alpha, (s.widgetOpacity * 255).round());
    });

    test('clear style is fully transparent', () {
      expect(widgetColours(s.copyWith(widgetStyle: 'transparent'), glow).alpha, 0);
    });

    test('custom style picks readable text for any background', () {
      final light = widgetColours(s.copyWith(widgetStyle: 'custom', widgetBg: 0xFFFFFFFF, widgetAccent: 0xFF000000), glow);
      expect(light.bg, 0xFFFFFFFF);
      expect(light.fg, isNot(0xFFFFFFFF)); // dark text on white
      expect(light.onAccent, isNot(0xFF000000)); // light icon on black button
      final dark = widgetColours(s.copyWith(widgetStyle: 'custom', widgetBg: 0xFF000000), glow);
      expect(dark.fg, 0xFFFFFFFF);
    });

    test('settings round-trip through JSON with sane clamping', () {
      final x = s.copyWith(crossfadeSeconds: 8, notificationExtra: 'shuffle', widgetStyle: 'light', widgetOpacity: 0.5, widgetPlaylistId: 3);
      final back = AppSettings.fromJson(x.toJson());
      expect(back.crossfadeSeconds, 8);
      expect(back.notificationExtra, 'shuffle');
      expect(back.widgetStyle, 'light');
      expect(back.widgetOpacity, 0.5);
      expect(back.widgetPlaylistId, 3);
      final wild = AppSettings.fromJson({...x.toJson(), 'crossfadeSeconds': 99, 'widgetOpacity': 4});
      expect(wild.crossfadeSeconds, 12);
      expect(wild.widgetOpacity, 1.0);
    });
  });
}
