/// The player's output volume (0–1).
///
/// Only the person's own choices and LULAMA's fades change it: the volume
/// slider, mute, the sleep-timer fade and a crossfade. The equaliser never
/// does: it keeps its level inside the audio effects instead (see
/// `eqLevels` in sound_controller.dart), so boosting bass can't make music
/// quieter.
///
/// [normalise] is the song's ReplayGain factor (1 when off or untagged).
double playerVolume({required double user, required bool muted, double sleepFade = 1, double crossfade = 1, double normalise = 1}) =>
    muted ? 0 : (user * sleepFade * crossfade * normalise).clamp(0.0, 1.0);
