/// The player's output volume (0–1).
///
/// Only the person's own choices and LULAMA's fades change it: the volume
/// slider, mute, the sleep-timer fade and a crossfade. The equaliser never
/// does: it keeps its level inside the audio effects instead (see
/// `eqLevels` in sound_controller.dart), so boosting bass can't make music
/// quieter.
double playerVolume({required double user, required bool muted, double sleepFade = 1, double crossfade = 1}) =>
    muted ? 0 : (user * sleepFade * crossfade).clamp(0.0, 1.0);
