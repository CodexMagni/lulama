import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../data/repositories/settings_repository.dart';
import '../player_controller.dart';

/// Equaliser + bass boost that changes the real audio (section 13).
/// Android: just_audio's AndroidEqualizer in the player's audio pipeline.
/// iOS: not wired yet — the UI says so instead of faking a slider.
class EqPreset {
  const EqPreset(this.name, this.bassDb, this.bands);
  final String name;
  final double bassDb;
  final List<double> bands;
}

const eqBandLabels = ['60', '230', '910', '3.6k', '14k'];
const eqBandFreqs = [60.0, 230.0, 910.0, 3600.0, 14000.0];
const maxBassDb = 12.0;

const eqPresets = [
  EqPreset('Normal', 0, [0, 0, 0, 0, 0]),
  EqPreset('Bass Boost', 9, [0, 0, 0, 0, 1]),
  EqPreset('Deep Bass', 12, [2, 1, 0, -1, 0]),
  EqPreset('Pop', 3, [1, 3, 2, 3, 3]),
  EqPreset('Rock', 5, [3, 1, -1, 3, 5]),
  EqPreset('Classical', 1, [2, 1, 0, 2, 4]),
  EqPreset('Jazz', 3, [2, 1, 1, 3, 3]),
  EqPreset('Electronic', 7, [2, 1, -2, 2, 4]),
  EqPreset('Vocal', 0, [-2, 0, 5, 4, 2]),
];

bool get eqSupported => Platform.isAndroid;

/// How much of the bass knob each design band receives.
const _bassShare = [1.0, 0.6, 0.0, 0.0, 0.0];

/// Final gain for each design band = band slider + bass share.
List<double> effectiveGains(List<double> bands, double bassDb) =>
    [for (var i = 0; i < 5; i++) (i < bands.length ? bands[i] : 0) + bassDb * _bassShare[i]];

/// The most any band may boost inside the equaliser itself.
const eqBoostCeilingDb = 3.0;

/// Largest extra "Loudness boost" the person can add on top.
const maxLoudnessBoostDb = 6.0;

/// What the phone's sound effects are set to for one EQ setting.
class EqLevels {
  const EqLevels({required this.bandGains, required this.preCutDb, required this.loudnessDb});

  /// Gain for each design band inside the equaliser (dB).
  final List<double> bandGains;

  /// How far every band was lowered to keep boosts under the ceiling (dB).
  final double preCutDb;

  /// Make-up gain in the loudness enhancer (dB): the pre-cut, plus any
  /// extra "Loudness boost". Its limiter stops the result from clipping.
  final double loudnessDb;
}

/// Volume-matched EQ: instead of turning the player down (which made
/// boosted presets quieter), every band is lowered by the same amount so no
/// band boosts more than [eqBoostCeilingDb], and the loudness enhancer adds
/// that amount back afterwards. The curve keeps its shape and the music
/// keeps its level. With [volumeMatch] off, bands are applied as they are.
EqLevels eqLevels(List<double> bands, double bassDb, {bool volumeMatch = true, double boostDb = 0}) {
  final gains = effectiveGains(bands, bassDb);
  final peak = gains.fold<double>(0, math.max);
  final preCut = volumeMatch ? math.max(0.0, peak - eqBoostCeilingDb) : 0.0;
  return EqLevels(
    bandGains: [for (final g in gains) g - preCut],
    preCutDb: preCut,
    loudnessDb: preCut + boostDb.clamp(0.0, maxLoudnessBoostDb),
  );
}

/// Index of the design band closest (in octaves) to [hz].
int nearestDesignBand(double hz) {
  var best = 0;
  var bestD = double.infinity;
  for (var i = 0; i < eqBandFreqs.length; i++) {
    final d = (math.log(hz / eqBandFreqs[i])).abs();
    if (d < bestD) {
      bestD = d;
      best = i;
    }
  }
  return best;
}

class SoundController {
  SoundController(this.ref);
  final Ref ref;
  AndroidEqualizerParameters? _params;

  /// Device band count and range, for display.
  Future<AndroidEqualizerParameters?> parameters() async {
    final eq = ref.read(audioHandlerProvider).equalizer;
    if (eq == null) return null;
    try {
      return _params ??= await eq.parameters;
    } catch (_) {
      return null; // Equaliser not ready until a song is loaded.
    }
  }

  Future<void> apply() async {
    final h = ref.read(audioHandlerProvider);
    final s = ref.read(settingsProvider);
    final eq = h.equalizer;
    final loud = h.loudness;
    if (eq == null) return;
    await eq.setEnabled(s.eqEnabled);
    if (!s.eqEnabled) {
      // Off means untouched sound: no EQ, no make-up gain.
      await loud?.setTargetGain(0);
      await loud?.setEnabled(false);
      return;
    }
    final params = await parameters();
    if (params == null) return;
    final levels = eqLevels(s.eqBands, s.bassDb, volumeMatch: s.eqVolumeMatch, boostDb: s.loudnessBoostDb);
    for (final band in params.bands) {
      final g = levels.bandGains[nearestDesignBand(band.centerFrequency)];
      await band.setGain(g.clamp(params.minDecibels, params.maxDecibels));
    }
    // Player volume is never touched: the level is restored here instead.
    await loud?.setTargetGain(levels.loudnessDb);
    await loud?.setEnabled(levels.loudnessDb > 0);
  }

  void _save(AppSettings Function(AppSettings) f) {
    ref.read(settingsProvider.notifier).update(f);
    apply();
  }

  void setEnabled(bool on) => _save((s) => s.copyWith(eqEnabled: on));

  void setBass(double db) =>
      _save((s) => s.copyWith(bassDb: db.clamp(0, maxBassDb).roundToDouble(), eqPreset: 'Custom', eqEnabled: true));

  void setVolumeMatch(bool on) => _save((s) => s.copyWith(eqVolumeMatch: on));

  void setLoudnessBoost(double db) =>
      _save((s) => s.copyWith(loudnessBoostDb: db.clamp(0, maxLoudnessBoostDb).roundToDouble()));

  void nudgeBass(double delta) => setBass(ref.read(settingsProvider).bassDb + delta);

  void setBand(int i, double db) => _save((s) {
        final bands = [...s.eqBands];
        bands[i] = db.clamp(-12, 12).roundToDouble();
        return s.copyWith(eqBands: bands, eqPreset: 'Custom', eqEnabled: true);
      });

  void applyPreset(EqPreset p) =>
      _save((s) => s.copyWith(eqBands: [...p.bands], bassDb: p.bassDb, eqPreset: p.name, eqEnabled: true));
}

final soundProvider = Provider<SoundController>(SoundController.new);
