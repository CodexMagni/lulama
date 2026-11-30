import '../../data/models/track.dart';
import '../utils/fuzzy_match.dart';
import '../utils/number_words.dart';

/// Rule-based voice command parser. Regex + keywords + number words +
/// Levenshtein. No AI model is involved.
sealed class VoiceCommand {
  const VoiceCommand(this.feedback);
  final String feedback;
  bool get matched => this is! VoiceUnknown;
}

enum TransportAction { play, pause, stop }

enum RepeatChoice { off, all, one }

enum MatchKind { song, artist, album, playlist }

class VoiceTransport extends VoiceCommand {
  const VoiceTransport(this.action, super.feedback);
  final TransportAction action;
}

class VoiceTrack extends VoiceCommand {
  const VoiceTrack({required this.next, required String feedback}) : super(feedback);
  final bool next;
}

class VoiceVolume extends VoiceCommand {
  const VoiceVolume(super.feedback, {this.level, this.delta, this.muted});
  final int? level;
  final int? delta;
  final bool? muted;
}

class VoiceShuffle extends VoiceCommand {
  const VoiceShuffle(this.enabled, super.feedback);
  final bool enabled;
}

class VoiceRepeat extends VoiceCommand {
  const VoiceRepeat(this.mode, super.feedback);
  final RepeatChoice mode;
}

class VoiceSeek extends VoiceCommand {
  const VoiceSeek(this.deltaSec, super.feedback);
  final int deltaSec;
}

class VoicePlayMatch extends VoiceCommand {
  const VoicePlayMatch(this.kind, this.key, this.label, super.feedback);
  final MatchKind kind;

  /// Track id (song), artist name, album id, or playlist id.
  final Object key;
  final String label;
}

class VoiceLike extends VoiceCommand {
  const VoiceLike() : super('Added to Liked songs');
}

class VoiceSleep extends VoiceCommand {
  const VoiceSleep(this.minutes, super.feedback);
  final int minutes;
}

class VoiceBass extends VoiceCommand {
  const VoiceBass(this.deltaDb, super.feedback);
  final int deltaDb;
}

class VoiceUnknown extends VoiceCommand {
  const VoiceUnknown() : super("Didn't catch that. Try 'next song'.");
}

const _minScore = 0.5;

VoiceCommand parseVoiceCommand(
  String transcript, {
  List<Track> tracks = const [],
  List<Playlist> playlists = const [],
}) {
  final s = transcript
      .toLowerCase()
      .replaceAll(RegExp(r'[.,!?"“”]'), '')
      .replaceAll(RegExp(r'^(hey lulama|lulama|please|can you|could you)\s+'), '')
      .replaceAll(RegExp(r'\s+please$'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (s.isEmpty) return const VoiceUnknown();

  bool m(String pattern) => RegExp('^(?:$pattern)\$').hasMatch(s);
  RegExpMatch? cap(String pattern) => RegExp('^(?:$pattern)\$').firstMatch(s);

  // Extras
  if (m(r'(like|love|favourite|favorite)( this| it)?( song| track)?|add to (liked|favourites|favorites)')) {
    return const VoiceLike();
  }
  final sleep = cap(r'(?:set (?:a )?)?sleep(?: timer)?(?: (?:in|for))? (.+?)(?: minutes?| mins?)?');
  if (sleep != null) {
    final n = parseSpokenNumber(sleep.group(1)!);
    if (n != null && n > 0 && n <= 240) return VoiceSleep(n, 'Sleep timer set for $n min');
  }
  if (m(r'bass (up|boost|more|higher)|(turn|crank) (the )?bass up|more bass|boost (the )?bass')) {
    return const VoiceBass(2, 'Bass +2 dB');
  }
  if (m(r'bass (down|less|lower)|turn (the )?bass down|less bass')) {
    return const VoiceBass(-2, 'Bass −2 dB');
  }

  // Modes
  if (m(r'shuffle( on)?|turn (on )?shuffle( on)?|enable shuffle|shuffle (it|my music)')) {
    return const VoiceShuffle(true, 'Shuffle on');
  }
  if (m(r'shuffle off|turn (off )?shuffle( off)?|disable shuffle|stop shuffl(e|ing)|no shuffle')) {
    return const VoiceShuffle(false, 'Shuffle off');
  }
  if (m(r'repeat (one|this|this song|track|song|1)|loop (this|this song|one)')) {
    return const VoiceRepeat(RepeatChoice.one, 'Repeat one');
  }
  if (m(r'repeat( all| on| everything)?|loop( all)?')) {
    return const VoiceRepeat(RepeatChoice.all, 'Repeat all');
  }
  if (m(r'repeat off|stop repeat(ing)?|no repeat|loop off')) {
    return const VoiceRepeat(RepeatChoice.off, 'Repeat off');
  }

  // Volume
  if (m(r'mute|mute (the )?(volume|sound|music)|silence')) {
    return const VoiceVolume('Muted', muted: true);
  }
  if (m(r'unmute|unmute (the )?(volume|sound|music)|sound on')) {
    return const VoiceVolume('Unmuted', muted: false);
  }
  if (m(r'(volume|turn it|turn the volume) up|louder|increase (the )?volume')) {
    return const VoiceVolume('Volume +10%', delta: 10);
  }
  if (m(r'(volume|turn it|turn the volume) down|quieter|softer|lower (the )?volume|decrease (the )?volume')) {
    return const VoiceVolume('Volume −10%', delta: -10);
  }
  final vol = cap(r'(?:set (?:the )?)?volume(?: to| at)? (.+)');
  if (vol != null) {
    final n = parseSpokenNumber(vol.group(1)!);
    if (n != null) {
      final level = n.clamp(0, 100);
      return VoiceVolume('Volume set to $level%', level: level);
    }
  }

  // Seek
  final fwd = cap(r'(?:skip |fast |jump )?forward(?: by)? (.+?)(?: seconds?| secs?)?|skip ahead (.+?)(?: seconds?| secs?)?');
  if (fwd != null) {
    final n = parseSpokenNumber(fwd.group(1) ?? fwd.group(2)!);
    if (n != null && n > 0) return VoiceSeek(n, 'Forward $n s');
  }
  final back = cap(r'(?:go |jump )?(?:back|rewind|backward)(?: by)? (.+?) (?:seconds?|secs?)|rewind (.+)');
  if (back != null) {
    final n = parseSpokenNumber(back.group(1) ?? back.group(2)!);
    if (n != null && n > 0) return VoiceSeek(-n, 'Back $n s');
  }

  // Track
  if (m(r'next|next (song|track|one)|skip|skip (this )?(song|track|it|this)|play next')) {
    return const VoiceTrack(next: true, feedback: 'Next song');
  }
  if (m(r'back|previous|prev|previous (song|track|one)|last (song|track)|go back|play previous')) {
    return const VoiceTrack(next: false, feedback: 'Previous song');
  }

  // Transport
  if (m(r'play|resume|start|continue|play music|start music|resume (music|playing)|keep playing|unpause')) {
    return const VoiceTransport(TransportAction.play, 'Playing');
  }
  if (m(r'pause|pause (music|it|this|the music)|hold on|wait')) {
    return const VoiceTransport(TransportAction.pause, 'Paused');
  }
  if (m(r'stop|stop (music|it|playing|the music)')) {
    return const VoiceTransport(TransportAction.stop, 'Stopped');
  }

  // Fuzzy library match.
  final artist = cap(r'play (?:the )?artist (.+)|play (?:songs |music )?by (.+)|play some (.+)');
  if (artist != null) {
    final q = (artist.group(1) ?? artist.group(2) ?? artist.group(3))!;
    final names = {for (final t in tracks) t.artist};
    final best = _best(q, names, (n) => n);
    if (best != null) return VoicePlayMatch(MatchKind.artist, best, best, 'Playing $best');
  }
  final album = cap(r'play (?:the )?album (.+)');
  if (album != null) {
    final byId = <int, Track>{for (final t in tracks) t.albumId: t};
    final best = _best(album.group(1)!, byId.values, (t) => t.album);
    if (best != null) {
      return VoicePlayMatch(MatchKind.album, best.albumId, best.album, 'Playing album ${best.album}');
    }
  }
  final pl = cap(r'play (?:my )?playlist (.+)|play (.+) playlist');
  if (pl != null) {
    final best = _best((pl.group(1) ?? pl.group(2))!, playlists, (p) => p.name);
    if (best != null) return VoicePlayMatch(MatchKind.playlist, best.id, best.name, 'Playing ${best.name}');
  }
  final song = cap(r'play (?:the )?(?:song )?(.+)');
  if (song != null) {
    final q = song.group(1)!;
    Track? bestTrack;
    var bestScore = 0.0;
    for (final t in tracks) {
      final sc = fuzzyScore(q, t.title);
      if (sc > bestScore) {
        bestScore = sc;
        bestTrack = t;
      }
    }
    if (bestTrack != null && bestScore >= _minScore) {
      return VoicePlayMatch(MatchKind.song, bestTrack.id, bestTrack.title, 'Playing ${bestTrack.title}');
    }
    // "play kesi" → artist.
    final best = _best(q, {for (final t in tracks) t.artist}, (n) => n);
    if (best != null) return VoicePlayMatch(MatchKind.artist, best, best, 'Playing $best');
  }

  return const VoiceUnknown();
}

T? _best<T>(String query, Iterable<T> items, String Function(T) label) {
  T? best;
  var bestScore = 0.0;
  for (final it in items) {
    final sc = fuzzyScore(query, label(it));
    if (sc > bestScore) {
      bestScore = sc;
      best = it;
    }
  }
  return bestScore >= _minScore ? best : null;
}
