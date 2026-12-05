import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/audio/effects/sound_controller.dart';
import 'package:lulama/core/logic/volume.dart';
import 'package:lulama/data/repositories/settings_repository.dart';

void main() {
  group('equaliser never makes music quieter', () {
    for (final p in eqPresets) {
      test('${p.name}: same curve, no band above +$eqBoostCeilingDb dB in the EQ, level restored', () {
        final want = effectiveGains(p.bands, p.bassDb);
        final l = eqLevels(p.bands, p.bassDb);

        // Inside the equaliser nothing boosts past the ceiling …
        for (final g in l.bandGains) {
          expect(g, lessThanOrEqualTo(eqBoostCeilingDb + 1e-9));
        }
        // … and the enhancer adds back exactly what was taken off, so every
        // band ends where the preset puts it (the curve is unchanged).
        expect(l.loudnessDb, closeTo(l.preCutDb, 1e-9));
        for (var i = 0; i < want.length; i++) {
          expect(l.bandGains[i] + l.loudnessDb, closeTo(want[i], 1e-9), reason: 'band $i');
        }
        // The midrange (≈1 kHz) is never pushed below where the preset puts it.
        expect(l.bandGains[2] + l.loudnessDb, greaterThanOrEqualTo(want[2] - 1e-9));
      });
    }

    test('presets that boost a lot get the pre-cut the plan predicts', () {
      EqLevels of(String name) {
        final p = eqPresets.firstWhere((x) => x.name == name);
        return eqLevels(p.bands, p.bassDb);
      }

      expect(of('Normal').preCutDb, 0);
      expect(of('Normal').loudnessDb, 0);
      expect(of('Deep Bass').preCutDb, closeTo(11, 1e-9)); // peak +14 → cut 11
      expect(of('Bass Boost').preCutDb, closeTo(6, 1e-9)); // peak +9 → cut 6
    });

    test('player volume is only the person\'s volume, mute and fades', () {
      for (final user in [0.0, 0.35, 0.8, 1.0]) {
        // Whatever the EQ is doing, the player gets exactly the user volume.
        expect(playerVolume(user: user, muted: false), user);
      }
      expect(playerVolume(user: 0.9, muted: true), 0);
      expect(playerVolume(user: 0.8, muted: false, sleepFade: 0.5), closeTo(0.4, 1e-9));
      expect(playerVolume(user: 1, muted: false, crossfade: 0.25), 0.25);
    });

    test('loudness boost adds 0–6 dB on top; Volume match off applies bands as they are', () {
      final boosted = eqLevels(const [0, 0, 0, 0, 0], 0, boostDb: 4);
      expect(boosted.preCutDb, 0);
      expect(boosted.loudnessDb, 4);
      expect(eqLevels(const [0, 0, 0, 0, 0], 0, boostDb: 50).loudnessDb, maxLoudnessBoostDb);

      final raw = eqLevels(const [2, 1, 0, -1, 0], 12, volumeMatch: false);
      expect(raw.preCutDb, 0);
      expect(raw.loudnessDb, 0);
      expect(raw.bandGains, effectiveGains(const [2, 1, 0, -1, 0], 12));
    });

    test('settings: Volume match on by default, boost saved and clamped', () {
      const d = AppSettings();
      expect(d.eqVolumeMatch, isTrue);
      expect(d.loudnessBoostDb, 0);
      final back = AppSettings.fromJson(d.copyWith(eqVolumeMatch: false, loudnessBoostDb: 3).toJson());
      expect(back.eqVolumeMatch, isFalse);
      expect(back.loudnessBoostDb, 3);
      expect(AppSettings.fromJson({...d.toJson(), 'loudnessBoostDb': 40}).loudnessBoostDb, 6);
      // Settings saved before this update keep working (fields missing).
      final old = Map<String, dynamic>.from(d.toJson())
        ..remove('eqVolumeMatch')
        ..remove('loudnessBoostDb');
      expect(AppSettings.fromJson(old).eqVolumeMatch, isTrue);
    });
  });
}
