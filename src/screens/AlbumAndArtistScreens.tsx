import React, { useMemo, useState } from 'react';
import {
  ChevronLeft,
  ListMusic,
  MoreHorizontal,
  Pause,
  Play,
  Repeat,
  Shuffle,
} from 'lucide-react';
import { GlassCircleButton, LimePillButton } from '../components/GlassUI';
import { EmptyLibraryStage } from '../components/PhoneMusicPicker';
import { TrackMenuModal } from '../components/TrackMenuModal';
import { rgbaFromHex } from '../core/atmosphere';
import { formatDuration, formatMinutes, formatTrackIndex } from '../core/durationFormat';
import { shuffleKeepingCurrent } from '../core/queueLogic';
import { useLulama } from '../state/LulamaContext';
import type { Track } from '../types/lulama';

export const AlbumScreen: React.FC = () => {
  const {
    tracks,
    selectedAlbumName,
    currentTrack,
    isPlaying,
    positionSec,
    playTrack,
    togglePlayPause,
    cycleRepeat,
    repeatMode,
    navigate,
    goBack,
    skin,
  } = useLulama();

  const [menuTrack, setMenuTrack] = useState<Track | null>(null);

  const albumTracks = useMemo(
    () =>
      tracks
        .filter((t) => t.album === selectedAlbumName)
        .sort((a, b) => a.trackNumber - b.trackNumber),
    [tracks, selectedAlbumName],
  );

  const lead = albumTracks[0] ?? tracks[0];
  if (!lead) {
    return (
      <EmptyLibraryStage
        title="No album loaded"
        subtitle="Add music from your phone to browse albums and tracks."
      />
    );
  }

  const totalSec = albumTracks.reduce((acc, t) => acc + t.durationSec, 0);
  const allUnplayed = albumTracks.every((t) => t.playCount === 0);
  const progress = currentTrack
    ? Math.max(0, Math.min(1, positionSec / Math.max(1, currentTrack.durationSec)))
    : 0;

  return (
    <div
      className="relative flex-1 flex flex-col min-h-0 overflow-hidden"
      style={{
        background: `linear-gradient(180deg, ${rgbaFromHex(lead.palette.vibrant, 0.72)} 0%, ${rgbaFromHex(lead.palette.dark, 0.94)} 45%, ${skin.tone} 100%)`,
      }}
    >
      <header className="px-5 pt-4 flex items-center justify-between">
        <GlassCircleButton size={42} aria-label="Back" onClick={goBack}>
          <ChevronLeft className="w-5 h-5" />
        </GlassCircleButton>
        <span className="text-base font-medium text-white">Album</span>
        <GlassCircleButton size={42} aria-label="Open queue" onClick={() => navigate('queue')}>
          <ListMusic className="w-5 h-5" />
        </GlassCircleButton>
      </header>

      <div className="flex-1 overflow-y-auto px-5 pt-10 pb-24">
        {allUnplayed && (
          <span className="inline-block px-3.5 py-1 rounded-full bg-white/12 border border-white/25 text-xs text-white mb-3">
            Never played · try it
          </span>
        )}
        <h1 className="font-display text-[48px] leading-[1.02] tracking-[-0.03em] font-bold text-white">
          {lead.album}
        </h1>
        <button
          type="button"
          onClick={() => navigate('artist', { artist: lead.artist })}
          className="mt-2 text-sm text-white/75 hover:text-white cursor-pointer"
        >
          {lead.artist} · {albumTracks.length} songs · {formatMinutes(totalSec)} mins
        </button>

        {/* Action Pills */}
        <div className="mt-5 flex items-center gap-3">
          <LimePillButton
            onClick={() =>
              playTrack(
                lead.id,
                albumTracks.map((t) => t.id),
              )
            }
          >
            <Play className="w-4 h-4 fill-current" /> Listen
          </LimePillButton>
          <LimePillButton
            variant="glass"
            onClick={() => {
              const ids = albumTracks.map((t) => t.id);
              const { queueIds } = shuffleKeepingCurrent(ids, 0);
              playTrack(queueIds[0], queueIds);
            }}
          >
            <Shuffle className="w-4 h-4" /> Shuffle
          </LimePillButton>
          <div className="ml-auto">
            <GlassCircleButton
              size={44}
              aria-label={`Cycle repeat: ${repeatMode}`}
              onClick={cycleRepeat}
              solidAccent={repeatMode !== 'off'}
            >
              <Repeat className="w-4 h-4" />
            </GlassCircleButton>
          </div>
        </div>

        {/* Tracks */}
        <div className="mt-6 divide-y divide-white/8">
          {albumTracks.map((t, idx) => {
            const active = currentTrack?.id === t.id;
            return (
              <div
                key={t.id}
                className="h-16 flex items-center gap-3.5"
              >
                <span
                  className="w-6 text-xs tabular-nums"
                  style={{ color: active ? skin.accent : 'rgba(255,255,255,0.5)' }}
                >
                  {formatTrackIndex(idx)}
                </span>
                <button
                  type="button"
                  onClick={() =>
                    playTrack(
                      t.id,
                      albumTracks.map((x) => x.id),
                    )
                  }
                  className="flex items-center gap-3 flex-1 min-w-0 text-left cursor-pointer"
                >
                  <img
                    src={t.artworkUrl}
                    alt={t.title}
                    className="w-11 h-11 rounded-xl object-cover shrink-0"
                  />
                  <div className="min-w-0 flex-1">
                    <div
                      className={`text-sm truncate ${
                        active ? 'font-bold text-white' : 'font-medium text-white/90'
                      }`}
                    >
                      {t.title}
                    </div>
                    <div className="text-xs text-white/55 tabular-nums">
                      {formatDuration(t.durationSec)}
                    </div>
                  </div>
                </button>
                <button
                  type="button"
                  aria-label={`More options for ${t.title}`}
                  onClick={() => setMenuTrack(t)}
                  className="w-10 h-10 rounded-full flex items-center justify-center text-white/65 hover:text-white cursor-pointer"
                >
                  <MoreHorizontal className="w-5 h-5" />
                </button>
              </div>
            );
          })}
        </div>
      </div>

      {/* Bottom Now Playing Glass Bar with Progress Ring */}
      {currentTrack && (
        <div className="absolute inset-x-4 bottom-4">
          <div
            className="h-16 rounded-full px-5 flex items-center justify-between border border-white/25 shadow-2xl"
            style={{
              backgroundColor: 'rgba(18,20,28,0.84)',
              backdropFilter: 'blur(20px)',
            }}
          >
            <button
              type="button"
              onClick={() => navigate('nowPlaying')}
              className="text-left min-w-0 flex-1 cursor-pointer"
            >
              <div className="text-[10px] uppercase tracking-[0.14em] text-white/55">
                NOW PLAYING
              </div>
              <div className="text-sm font-semibold text-white truncate">
                {currentTrack.title}
              </div>
            </button>
            <button
              type="button"
              aria-label={isPlaying ? 'Pause' : 'Play'}
              onClick={togglePlayPause}
              className="relative w-11 h-11 rounded-full flex items-center justify-center cursor-pointer"
            >
              <svg className="w-11 h-11 -rotate-90" viewBox="0 0 44 44">
                <circle
                  cx="22"
                  cy="22"
                  r="19"
                  fill="none"
                  stroke="rgba(255,255,255,0.2)"
                  strokeWidth="2.5"
                />
                <circle
                  cx="22"
                  cy="22"
                  r="19"
                  fill="none"
                  stroke="#FFFFFF"
                  strokeWidth="2.5"
                  strokeDasharray={2 * Math.PI * 19}
                  strokeDashoffset={2 * Math.PI * 19 * (1 - progress)}
                />
              </svg>
              <span className="absolute text-white">
                {isPlaying ? <Pause className="w-4 h-4 fill-current" /> : <Play className="w-4 h-4 fill-current ml-0.5" />}
              </span>
            </button>
          </div>
        </div>
      )}

      <TrackMenuModal track={menuTrack} onClose={() => setMenuTrack(null)} />
    </div>
  );
};

export const ArtistScreen: React.FC = () => {
  const { tracks, selectedArtistName, playTrack, navigate, goBack, skin } = useLulama();

  const artistTracks = useMemo(
    () => tracks.filter((t) => t.artist === selectedArtistName),
    [tracks, selectedArtistName],
  );
  const lead = artistTracks[0] ?? tracks[0];
  if (!lead) {
    return (
      <EmptyLibraryStage
        title="No artist loaded"
        subtitle="Add music from your phone to browse artists and songs."
      />
    );
  }

  const topByPlays = [...artistTracks].sort((a, b) => b.playCount - a.playCount);
  const albums = Array.from(new Set(artistTracks.map((t) => t.album))).map((name) => {
    const albumSong = artistTracks.find((t) => t.album === name)!;
    return {
      name,
      year: albumSong.year,
      artworkUrl: albumSong.artworkUrl,
    };
  });

  const minsPlayed = Math.round(
    artistTracks.reduce((acc, t) => acc + t.playCount * (t.durationSec / 60), 0),
  );
  const artistTotals = new Map<string, number>();
  for (const t of tracks) {
    artistTotals.set(t.artist, (artistTotals.get(t.artist) ?? 0) + t.playCount);
  }
  const thisArtistPlays = artistTotals.get(lead.artist) ?? 0;
  const maxArtistPlays = Math.max(0, ...artistTotals.values());
  const isTopArtist = thisArtistPlays > 0 && thisArtistPlays === maxArtistPlays;

  return (
    <div
      className="flex-1 flex flex-col min-h-0 overflow-y-auto"
      style={{
        background: `linear-gradient(180deg, ${rgbaFromHex(lead.palette.vibrant, 0.72)} 0%, ${rgbaFromHex(lead.palette.dark, 0.94)} 45%, ${skin.tone} 100%)`,
      }}
    >
      <header className="px-5 pt-4 flex items-center justify-between">
        <GlassCircleButton size={42} aria-label="Back" onClick={goBack}>
          <ChevronLeft className="w-5 h-5" />
        </GlassCircleButton>
        <span className="text-base font-medium text-white">Artist</span>
        <div className="w-[42px]" />
      </header>

      <div className="px-5 pt-10 pb-8">
        {isTopArtist && (
          <span className="inline-block px-3.5 py-1 rounded-full bg-white/12 border border-white/25 text-xs text-white mb-3">
            Your #1 artist
          </span>
        )}
        <h1 className="font-display text-[48px] leading-[1.02] tracking-[-0.03em] font-bold text-white">
          {lead.artist}
        </h1>
        <p className="mt-2 text-sm text-white/75 tabular-nums">
          {artistTracks.length} songs · {albums.length} albums · {minsPlayed} minutes played
        </p>

        <div className="mt-5 flex items-center gap-3">
          <LimePillButton
            onClick={() =>
              playTrack(
                topByPlays[0].id,
                topByPlays.map((t) => t.id),
              )
            }
          >
            <Play className="w-4 h-4 fill-current" /> Listen
          </LimePillButton>
          <LimePillButton
            variant="glass"
            onClick={() => {
              const ids = artistTracks.map((t) => t.id);
              const { queueIds } = shuffleKeepingCurrent(ids, 0);
              playTrack(queueIds[0], queueIds);
            }}
          >
            <Shuffle className="w-4 h-4" /> Shuffle
          </LimePillButton>
        </div>

        {/* Top Songs */}
        <div className="mt-8">
          <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2">
            TOP SONGS · BY YOUR PLAYS
          </h2>
          <div className="divide-y divide-white/8">
            {topByPlays.map((t, idx) => (
              <button
                key={t.id}
                type="button"
                onClick={() =>
                  playTrack(
                    t.id,
                    topByPlays.map((x) => x.id),
                  )
                }
                className="w-full h-13 flex items-center justify-between text-left hover:bg-white/5 px-1 rounded-lg cursor-pointer"
              >
                <div className="flex items-center gap-3.5 min-w-0">
                  <span className="text-xs text-white/50 tabular-nums w-5">
                    {formatTrackIndex(idx)}
                  </span>
                  <span className="text-sm font-semibold text-white truncate">
                    {t.title}
                  </span>
                </div>
                <span className="text-xs text-white/60 tabular-nums">
                  {t.playCount} plays
                </span>
              </button>
            ))}
          </div>
        </div>

        {/* Albums row */}
        <div className="mt-7">
          <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-3">
            ALBUMS
          </h2>
          <div className="flex gap-3.5 overflow-x-auto pb-2">
            {albums.map((al) => (
              <button
                key={al.name}
                type="button"
                onClick={() => navigate('album', { album: al.name })}
                className="w-36 shrink-0 text-left cursor-pointer group"
              >
                <div className="w-36 h-36 rounded-[22px] overflow-hidden border border-white/15">
                  <img
                    src={al.artworkUrl}
                    alt={al.name}
                    className="w-full h-full object-cover group-hover:scale-105 transition-transform"
                  />
                </div>
                <div className="mt-2 text-xs font-medium text-white truncate">
                  {al.name} · {al.year}
                </div>
              </button>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
};
