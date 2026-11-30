import type { Playlist, RepeatMode, Track } from '../types/lulama';

export type VoiceCommandResult =
  | { matched: true; type: 'transport'; action: 'play' | 'pause' | 'stop'; feedback: string }
  | { matched: true; type: 'track'; action: 'next' | 'previous'; feedback: string }
  | { matched: true; type: 'volume'; level?: number; delta?: number; muted?: boolean; feedback: string }
  | { matched: true; type: 'shuffle'; enabled: boolean; feedback: string }
  | { matched: true; type: 'repeat'; mode: RepeatMode; feedback: string }
  | { matched: true; type: 'seek'; deltaSec: number; feedback: string }
  | { matched: true; type: 'playMatch'; kind: 'song' | 'artist' | 'album' | 'playlist'; id: string; query: string; feedback: string }
  | { matched: true; type: 'like'; feedback: string }
  | { matched: true; type: 'sleep'; minutes: number; feedback: string }
  | { matched: true; type: 'bass'; deltaDb: number; feedback: string }
  | { matched: false; feedback: string };

const ONES: Record<string, number> = {
  zero: 0, one: 1, two: 2, three: 3, four: 4, five: 5,
  six: 6, seven: 7, eight: 8, nine: 9, ten: 10,
  eleven: 11, twelve: 12, thirteen: 13, fourteen: 14, fifteen: 15,
  sixteen: 16, seventeen: 17, eighteen: 18, nineteen: 19,
};

const TENS: Record<string, number> = {
  twenty: 20, thirty: 30, forty: 40, fifty: 50,
  sixty: 60, seventy: 70, eighty: 80, ninety: 90,
};

export function parseSpokenNumber(raw: string): number | null {
  const clean = raw.toLowerCase().replace(/percent|%/g, '').trim();
  const digitsMatch = clean.match(/\b(\d{1,3})\b/);
  if (digitsMatch) return parseInt(digitsMatch[1], 10);

  if (clean.includes('hundred')) return 100;

  const words = clean.split(/[\s-]+/).filter(Boolean);
  let total = 0;
  let found = false;
  for (const w of words) {
    if (w in TENS) {
      total += TENS[w];
      found = true;
    } else if (w in ONES) {
      total += ONES[w];
      found = true;
    }
  }
  return found ? total : null;
}

export function levenshtein(a: string, b: string): number {
  const s = a.toLowerCase();
  const t = b.toLowerCase();
  if (s === t) return 0;
  if (s.length === 0) return t.length;
  if (t.length === 0) return s.length;

  const dp: number[] = Array.from({ length: t.length + 1 }, (_, i) => i);
  for (let i = 1; i <= s.length; i++) {
    let prev = dp[0];
    dp[0] = i;
    for (let j = 1; j <= t.length; j++) {
      const temp = dp[j];
      const cost = s[i - 1] === t[j - 1] ? 0 : 1;
      dp[j] = Math.min(dp[j] + 1, dp[j - 1] + 1, prev + cost);
      prev = temp;
    }
  }
  return dp[t.length];
}

export function fuzzyScore(query: string, candidate: string): number {
  const q = query.trim().toLowerCase();
  const c = candidate.trim().toLowerCase();
  if (!q || !c) return 0;
  if (c === q) return 1;
  if (c.startsWith(q)) return 0.95;
  if (c.includes(q)) return 0.85;
  const dist = levenshtein(q, c);
  const maxLen = Math.max(q.length, c.length);
  const sim = 1 - dist / maxLen;
  // Also check word-level similarity
  const cWords = c.split(/\s+/);
  let bestWord = sim;
  for (const w of cWords) {
    const wd = levenshtein(q, w);
    const ws = 1 - wd / Math.max(q.length, w.length);
    if (ws > bestWord) bestWord = ws;
  }
  return bestWord;
}

export function parseVoiceCommand(
  transcript: string,
  library: { tracks: Track[]; playlists: Playlist[] },
): VoiceCommandResult {
  const raw = transcript.trim();
  const lower = raw.toLowerCase().replace(/[.,!?"]/g, '').trim();

  if (!lower) {
    return { matched: false, feedback: "Didn't catch that. Try 'next song'." };
  }

  // Extras: like this
  if (/^(like|love|favourite|favorite)(\s+this(\s+song|\s+track)?)?$/.test(lower)) {
    return { matched: true, type: 'like', feedback: 'Added to Liked songs' };
  }

  // Sleep timer: "sleep in 20 minutes", "sleep timer 15"
  const sleepMatch = lower.match(/^sleep(?:\s+timer)?(?:\s+in)?\s+(.+?)(?:\s+minutes?|\s+mins?)?$/);
  if (sleepMatch) {
    const mins = parseSpokenNumber(sleepMatch[1]);
    if (mins !== null && mins > 0 && mins <= 240) {
      return {
        matched: true,
        type: 'sleep',
        minutes: mins,
        feedback: `Sleep timer set for ${mins} min`,
      };
    }
  }

  // Bass up / down
  if (/^bass\s+(up|boost|more)$/.test(lower) || /^turn\s+bass\s+up$/.test(lower)) {
    return { matched: true, type: 'bass', deltaDb: 2, feedback: 'Bass +2 dB' };
  }
  if (/^bass\s+(down|less|lower)$/.test(lower) || /^turn\s+bass\s+down$/.test(lower)) {
    return { matched: true, type: 'bass', deltaDb: -2, feedback: 'Bass −2 dB' };
  }

  // Shuffle on / off
  if (/^shuffle\s+on$/.test(lower) || /^turn\s+shuffle\s+on$/.test(lower) || /^enable\s+shuffle$/.test(lower)) {
    return { matched: true, type: 'shuffle', enabled: true, feedback: 'Shuffle on' };
  }
  if (/^shuffle\s+off$/.test(lower) || /^turn\s+shuffle\s+off$/.test(lower) || /^disable\s+shuffle$/.test(lower)) {
    return { matched: true, type: 'shuffle', enabled: false, feedback: 'Shuffle off' };
  }

  // Repeat one / all / off
  if (/^repeat\s+(one|track|song|1)$/.test(lower)) {
    return { matched: true, type: 'repeat', mode: 'one', feedback: 'Repeat one' };
  }
  if (/^repeat\s+(all|on)$/.test(lower)) {
    return { matched: true, type: 'repeat', mode: 'all', feedback: 'Repeat all' };
  }
  if (/^repeat\s+off$/.test(lower)) {
    return { matched: true, type: 'repeat', mode: 'off', feedback: 'Repeat off' };
  }

  // Volume
  if (/^(mute|mute\s+volume|silence)$/.test(lower)) {
    return { matched: true, type: 'volume', muted: true, feedback: 'Muted' };
  }
  if (/^(unmute|unmute\s+volume)$/.test(lower)) {
    return { matched: true, type: 'volume', muted: false, feedback: 'Unmuted' };
  }
  if (/^(volume\s+up|louder|turn\s+it\s+up)$/.test(lower)) {
    return { matched: true, type: 'volume', delta: 10, feedback: 'Volume +10%' };
  }
  if (/^(volume\s+down|quieter|softer|turn\s+it\s+down)$/.test(lower)) {
    return { matched: true, type: 'volume', delta: -10, feedback: 'Volume −10%' };
  }
  const volMatch = lower.match(/^(?:set\s+)?volume(?:\s+to)?\s+(.+)$/);
  if (volMatch) {
    const level = parseSpokenNumber(volMatch[1]);
    if (level !== null) {
      const clamped = Math.max(0, Math.min(100, level));
      return {
        matched: true,
        type: 'volume',
        level: clamped,
        feedback: `Volume set to ${clamped}%`,
      };
    }
  }

  // Seek forward / back N seconds
  const fwdMatch = lower.match(/^(?:skip\s+|fast\s+)?forward(?:\s+by)?\s+(.+?)(?:\s+seconds?|\s+secs?)?$/);
  if (fwdMatch) {
    const secs = parseSpokenNumber(fwdMatch[1]);
    if (secs !== null && secs > 0) {
      return {
        matched: true,
        type: 'seek',
        deltaSec: secs,
        feedback: `Forwarded ${secs} s`,
      };
    }
  }
  const backSeekMatch = lower.match(/^(?:back|rewind)(?:\s+by)?\s+(.+?)\s+(?:seconds?|secs?)$/);
  if (backSeekMatch) {
    const secs = parseSpokenNumber(backSeekMatch[1]);
    if (secs !== null && secs > 0) {
      return {
        matched: true,
        type: 'seek',
        deltaSec: -secs,
        feedback: `Rewound ${secs} s`,
      };
    }
  }

  // Track navigation
  if (/^(next|next\s+song|next\s+track|skip|skip\s+song|skip\s+track)$/.test(lower)) {
    return { matched: true, type: 'track', action: 'next', feedback: 'Next song' };
  }
  if (/^(back|previous|prev|previous\s+song|previous\s+track|go\s+back)$/.test(lower)) {
    return { matched: true, type: 'track', action: 'previous', feedback: 'Previous song' };
  }

  // Transport
  if (/^(play|resume|start|start\s+music)$/.test(lower)) {
    return { matched: true, type: 'transport', action: 'play', feedback: 'Playing' };
  }
  if (/^(pause|pause\s+music|hold\s+on)$/.test(lower)) {
    return { matched: true, type: 'transport', action: 'pause', feedback: 'Paused' };
  }
  if (/^(stop|stop\s+music)$/.test(lower)) {
    return { matched: true, type: 'transport', action: 'stop', feedback: 'Stopped' };
  }

  // Fuzzy library match: play artist/album/playlist/song
  const artistPlay = lower.match(/^play\s+artist\s+(.+)$/);
  if (artistPlay) {
    const q = artistPlay[1].trim();
    const artists = Array.from(new Set(library.tracks.map((t) => t.artist)));
    let best = '';
    let bestScore = 0;
    for (const a of artists) {
      const s = fuzzyScore(q, a);
      if (s > bestScore) {
        bestScore = s;
        best = a;
      }
    }
    if (best && bestScore >= 0.48) {
      const track = library.tracks.find((t) => t.artist === best)!;
      return {
        matched: true,
        type: 'playMatch',
        kind: 'artist',
        id: track.id,
        query: best,
        feedback: `Playing ${best}`,
      };
    }
  }

  const albumPlay = lower.match(/^play\s+album\s+(.+)$/);
  if (albumPlay) {
    const q = albumPlay[1].trim();
    const albums = Array.from(new Set(library.tracks.map((t) => t.album)));
    let best = '';
    let bestScore = 0;
    for (const al of albums) {
      const s = fuzzyScore(q, al);
      if (s > bestScore) {
        bestScore = s;
        best = al;
      }
    }
    if (best && bestScore >= 0.48) {
      const track = library.tracks.find((t) => t.album === best)!;
      return {
        matched: true,
        type: 'playMatch',
        kind: 'album',
        id: track.id,
        query: best,
        feedback: `Playing album ${best}`,
      };
    }
  }

  const playlistPlay = lower.match(/^play\s+playlist\s+(.+)$/);
  if (playlistPlay) {
    const q = playlistPlay[1].trim();
    let bestPl: Playlist | null = null;
    let bestScore = 0;
    for (const pl of library.playlists) {
      const s = fuzzyScore(q, pl.name);
      if (s > bestScore) {
        bestScore = s;
        bestPl = pl;
      }
    }
    if (bestPl && bestScore >= 0.48) {
      return {
        matched: true,
        type: 'playMatch',
        kind: 'playlist',
        id: bestPl.id,
        query: bestPl.name,
        feedback: `Playing ${bestPl.name}`,
      };
    }
  }

  const songPlay = lower.match(/^play\s+(?:song\s+)?(.+)$/);
  if (songPlay) {
    const q = songPlay[1].trim();
    let bestTrack: Track | null = null;
    let bestScore = 0;
    for (const t of library.tracks) {
      const s = Math.max(fuzzyScore(q, t.title), fuzzyScore(q, t.artist) * 0.9);
      if (s > bestScore) {
        bestScore = s;
        bestTrack = t;
      }
    }
    if (bestTrack && bestScore >= 0.5) {
      return {
        matched: true,
        type: 'playMatch',
        kind: 'song',
        id: bestTrack.id,
        query: bestTrack.title,
        feedback: `Playing ${bestTrack.title}`,
      };
    }
  }

  return { matched: false, feedback: "Didn't catch that. Try 'next song'." };
}
