import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../audio/effects/sound_controller.dart';
import '../../audio/player_controller.dart';
import '../../audio/sleep_timer.dart';
import '../../core/logic/voice_parser.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/pressable.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';

/// Runs a parsed command against the player. Returns the feedback text.
Future<String> executeVoiceCommand(WidgetRef ref, VoiceCommand c) async {
  final h = ref.read(audioHandlerProvider);
  final player = ref.read(playerProvider);
  final lib = ref.read(libraryProvider);
  switch (c) {
    case VoiceTransport(:final action):
      switch (action) {
        case TransportAction.play:
          await (h.current == null ? player.toggle() : h.play());
        case TransportAction.pause:
          await h.pause();
        case TransportAction.stop:
          await h.pause();
          await h.seek(Duration.zero);
      }
    case VoiceTrack(:final next):
      await (next ? player.next() : player.previous());
    case VoiceVolume(:final level, :final delta, :final muted):
      if (muted != null) {
        h.setMuted(muted);
      } else if (level != null) {
        player.setVolume(level / 100);
      } else if (delta != null) {
        player.setVolume((h.userVolume + delta / 100).clamp(0, 1));
      }
    case VoiceShuffle(:final enabled):
      await h.setShuffle(enabled);
    case VoiceRepeat(:final mode):
      await h.player.setLoopMode(switch (mode) {
        RepeatChoice.off => LoopMode.off,
        RepeatChoice.all => LoopMode.all,
        RepeatChoice.one => LoopMode.one,
      });
    case VoiceSeek(:final deltaSec):
      await player.seekBy(deltaSec);
    case VoicePlayMatch(:final kind, :final key):
      switch (kind) {
        case MatchKind.song:
          final i = lib.tracks.indexWhere((t) => t.id == key);
          if (i >= 0) await player.playList(lib.tracks, index: i);
        case MatchKind.artist:
          final a = lib.artist(key as String);
          if (a != null) await player.playList(a.tracks);
        case MatchKind.album:
          final a = lib.album(key as int);
          if (a != null) await player.playList(a.tracks);
        case MatchKind.playlist:
          final p = ref.read(playlistsProvider).where((p) => p.id == key).firstOrNull;
          if (p != null) await player.playList(lib.resolve(p.trackIds));
      }
    case VoiceLike():
      final t = h.current;
      if (t == null) return 'Nothing is playing';
      await ref.read(libraryProvider.notifier).setLiked(t.id, true);
      h.refreshControls();
    case VoiceSleep(:final minutes):
      ref.read(sleepTimerProvider.notifier).start(Duration(minutes: minutes), fade: ref.read(settingsProvider).sleepFade);
    case VoiceBass(:final deltaDb):
      if (!eqSupported) return 'Bass needs the iOS sound module';
      ref.read(soundProvider).nudgeBass(deltaDb.toDouble());
    case VoiceUnknown():
      break;
  }
  return c.feedback;
}

const _examples = [
  'next', 'back', 'pause', 'volume 30', 'shuffle on', 'forward 30 seconds',
  'sleep in 20 minutes', 'bass up', 'repeat one', 'like this',
];

/// Voice control (7.14). Push-to-talk with the phone's own recogniser.
class VoiceScreen extends ConsumerStatefulWidget {
  const VoiceScreen({super.key});
  @override
  ConsumerState<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends ConsumerState<VoiceScreen> with SingleTickerProviderStateMixin {
  final _stt = SpeechToText();
  bool _ready = false;
  bool _listening = false;
  String _transcript = '';
  String? _result;
  bool _ok = true;
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void dispose() {
    _stt.cancel();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_listening) {
      await _stt.stop();
      return;
    }
    if (!_ready) {
      _ready = await _stt.initialize(onStatus: (s) {
        if (s == 'done' || s == 'notListening') _stopped();
      }, onError: (_) => _stopped());
      if (!_ready) {
        setState(() {
          _ok = false;
          _result = 'Speech recognition isn\'t available on this phone.';
        });
        return;
      }
    }
    setState(() {
      _listening = true;
      _transcript = '';
      _result = null;
    });
    _pulse.repeat();
    await _stt.listen(
      onResult: (r) {
        setState(() => _transcript = r.recognizedWords);
        if (r.finalResult) _run(r.recognizedWords);
      },
      listenOptions: SpeechListenOptions(
        listenFor: const Duration(seconds: 8),
        pauseFor: const Duration(seconds: 2),
        partialResults: true,
        cancelOnError: true,
      ),
    );
  }

  void _stopped() {
    if (!mounted) return;
    _pulse.stop();
    setState(() => _listening = false);
  }

  Future<void> _run(String said) async {
    final lib = ref.read(libraryProvider);
    final cmd = parseVoiceCommand(said, tracks: lib.tracks, playlists: ref.read(playlistsProvider));
    final feedback = await executeVoiceCommand(ref, cmd);
    if (!mounted) return;
    setState(() {
      _transcript = said;
      _ok = cmd.matched;
      _result = feedback;
    });
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(
          voiceLog: [VoiceLogEntry(said, feedback, cmd.matched), ...s.voiceLog].take(10).toList(),
        ));
  }

  @override
  Widget build(BuildContext context) {
    final skin = ref.watch(skinProvider);
    final log = ref.watch(settingsProvider.select((s) => s.voiceLog));
    return Scaffold(
      backgroundColor: skin.tone,
      body: AtmosphereBackground(
        useArtwork: false,
        fadeStop: 0.75,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              const ScreenHeader(title: 'Voice', leadingIcon: LI.close, leadingLabel: 'Close voice'),
              const SizedBox(height: 22),
              Center(child: Text(_listening ? 'LISTENING' : 'TAP THE MIC AND SPEAK', style: T.label(color: Colors.white70))),
              const SizedBox(height: 26),
              Center(
                child: SizedBox.square(
                  dimension: 240,
                  child: Stack(alignment: Alignment.center, children: [
                    for (final r in [1.0, 0.72])
                      AnimatedBuilder(
                        animation: _pulse,
                        builder: (_, _) {
                          final grow = _listening ? 1 + 0.08 * (r == 1 ? _pulse.value : 1 - _pulse.value) : 1.0;
                          return Container(
                            width: 240 * r * grow,
                            height: 240 * r * grow,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: (_listening ? skin.accent : Colors.white).withValues(alpha: 0.22)),
                            ),
                          );
                        },
                      ),
                    Pressable(
                      onTap: _toggle,
                      semanticLabel: _listening ? 'Stop listening' : 'Start listening',
                      child: AnimatedContainer(
                        duration: LulamaTokens.ui,
                        width: 112,
                        height: 112,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _listening ? skin.accent : Colors.white.withValues(alpha: 0.14),
                          border: Border.all(color: _listening ? skin.accent : LulamaTokens.glassStroke),
                          boxShadow: _listening ? [BoxShadow(color: skin.accent.withValues(alpha: 0.5), blurRadius: 40)] : null,
                        ),
                        child: Icon(LI.mic, size: 40, color: _listening ? skin.onAccent : Colors.white),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 22),
              if (_transcript.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Text('“$_transcript”', textAlign: TextAlign.center, style: T.display(32, weight: FontWeight.w600)),
                ),
              const SizedBox(height: 16),
              if (_result != null)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                    decoration: BoxDecoration(
                      color: _ok ? skin.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      border: _ok ? null : Border.all(color: LulamaTokens.salmon),
                    ),
                    child: Text(_result!, style: T.body(16, weight: FontWeight.w600, color: _ok ? skin.onAccent : LulamaTokens.salmon)),
                  ),
                ),
              const SectionLabel('Try saying · tap to test'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final e in _examples) GlassPill(label: e, height: 40, onTap: () => _run(e)),
                ]),
              ),
              if (log.isNotEmpty) ...[
                const SectionLabel('Last commands'),
                for (final e in log)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 22),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: LulamaTokens.hairline))),
                    child: Row(children: [
                      Expanded(child: Text('"${e.said}"', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17))),
                      Text(e.result, style: T.body(15, color: e.ok ? LulamaTokens.text2 : LulamaTokens.salmon)),
                    ]),
                  ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 24, 32, 0),
                child: Text(
                  'Uses your phone\'s own speech recogniser (Android or iOS may process speech on-device or on its own servers). '
                  'LULAMA matches commands with simple rules, no AI, and sends nothing anywhere itself.',
                  textAlign: TextAlign.center,
                  style: T.body(14, color: LulamaTokens.text2, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
