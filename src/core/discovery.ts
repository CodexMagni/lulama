import type { Track } from '../types/lulama';

export const DISCOVERY_ROTATE_SEC = 180; // 3 minutes

export const DISCOVERY_LABELS = [
  "You haven't played this yet",
  'Give this one a chance',
  'Hidden in your library',
  'Never played · try this album',
] as const;

export interface DiscoveryResult {
  mode: 'unplayed' | 'rediscover' | 'empty';
  kind: 'song' | 'album';
  label: string;
  track: Track | null;
  albumTracks: Track[];
  recentPickIds: string[];
}

export function pickNextDiscovery(params: {
  tracks: Track[];
  recentPickIds: string[];
  lastKind: 'song' | 'album';
  labelIndex: number;
  nowMs?: number;
}): DiscoveryResult {
  const { tracks, recentPickIds, lastKind, labelIndex, nowMs = Date.now() } = params;

  if (tracks.length === 0) {
    return {
      mode: 'empty',
      kind: 'song',
      label: 'Add music',
      track: null,
      albumTracks: [],
      recentPickIds,
    };
  }

  const nextKind: 'song' | 'album' = lastKind === 'song' ? 'album' : 'song';
  const unplayed = tracks.filter((t) => t.playCount === 0);

  if (unplayed.length > 0) {
    const notRecent = unplayed.filter((t) => !recentPickIds.includes(t.id));
    const pool = notRecent.length > 0 ? notRecent : unplayed;
    let chosen = pool[0];

    if (nextKind === 'album') {
      // Prefer an album whose tracks are mostly unplayed
      const albumCounts = new Map<string, Track[]>();
      for (const t of pool) {
        const list = albumCounts.get(t.album) ?? [];
        list.push(t);
        albumCounts.set(t.album, list);
      }
      let bestAlbumTrack: Track | null = null;
      let bestLen = 0;
      for (const list of albumCounts.values()) {
        if (list.length > bestLen) {
          bestLen = list.length;
          bestAlbumTrack = list[0];
        }
      }
      if (bestAlbumTrack) chosen = bestAlbumTrack;
    }

    const updatedRecent = [chosen.id, ...recentPickIds.filter((id) => id !== chosen.id)].slice(0, 10);
    const albumTracks = tracks
      .filter((t) => t.album === chosen.album)
      .sort((a, b) => a.trackNumber - b.trackNumber);

    const label =
      nextKind === 'album'
        ? DISCOVERY_LABELS[3]
        : DISCOVERY_LABELS[labelIndex % 3];

    return {
      mode: 'unplayed',
      kind: nextKind,
      label,
      track: chosen,
      albumTracks,
      recentPickIds: updatedRecent,
    };
  }

  // All played -> Rediscover: least played in 30 days
  const thirtyDaysAgo = nowMs - 30 * 24 * 60 * 60 * 1000;
  const candidates = [...tracks].sort((a, b) => {
    const aRecent = a.lastPlayedAt && a.lastPlayedAt >= thirtyDaysAgo ? a.playCount : 0;
    const bRecent = b.lastPlayedAt && b.lastPlayedAt >= thirtyDaysAgo ? b.playCount : 0;
    if (aRecent !== bRecent) return aRecent - bRecent;
    return a.playCount - b.playCount;
  });

  const nonRecent = candidates.filter((t) => !recentPickIds.includes(t.id));
  const chosen = (nonRecent.length > 0 ? nonRecent : candidates)[0];
  const updatedRecent = [chosen.id, ...recentPickIds.filter((id) => id !== chosen.id)].slice(0, 10);
  const albumTracks = tracks
    .filter((t) => t.album === chosen.album)
    .sort((a, b) => a.trackNumber - b.trackNumber);

  return {
    mode: 'rediscover',
    kind: nextKind,
    label: 'Rediscover · least played lately',
    track: chosen,
    albumTracks,
    recentPickIds: updatedRecent,
  };
}
