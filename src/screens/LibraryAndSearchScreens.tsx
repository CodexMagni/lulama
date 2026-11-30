import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  ArrowUpDown,
  ChevronLeft,
  FolderPlus,
  Mic,
  MoreHorizontal,
  RefreshCw,
  Search,
  X,
} from 'lucide-react';
import { GlassCircleButton, LimePillButton } from '../components/GlassUI';
import { TrackMenuModal } from '../components/TrackMenuModal';
import { pickContrastingText, rgbaFromHex } from '../core/atmosphere';
import { formatDuration } from '../core/durationFormat';
import { fuzzyScore } from '../core/voiceParser';
import { useLulama } from '../state/LulamaContext';
import type { Track } from '../types/lulama';

type LibTab = 'songs' | 'albums' | 'artists' | 'favourites' | 'recent';
type SortKey = 'name' | 'artist' | 'dateAdded' | 'plays';

export const LibraryScreen: React.FC = () => {
  const {
    tracks,
    currentTrack,
    playTrack,
    navigate,
    importAudioFiles,
    rescanLibrary,
    skin,
  } = useLulama();

  const [tab, setTab] = useState<LibTab>('songs');
  const [sortBy, setSortBy] = useState<SortKey>('name');
  const [menuTrack, setMenuTrack] = useState<Track | null>(null);
  const fileRef = useRef<HTMLInputElement | null>(null);

  const accentInk = pickContrastingText(skin.accent);
  const albumCount = new Set(tracks.map((t) => t.album)).size;
  const artistCount = new Set(tracks.map((t) => t.artist)).size;

  const sortedTracks = useMemo(() => {
    let base = [...tracks];
    if (tab === 'favourites') base = base.filter((t) => t.liked);
    if (tab === 'recent') {
      base = base.sort((a, b) => (b.lastPlayedAt ?? b.addedAt) - (a.lastPlayedAt ?? a.addedAt));
      return base;
    }
    switch (sortBy) {
      case 'name':
        return base.sort((a, b) => a.title.localeCompare(b.title));
      case 'artist':
        return base.sort((a, b) => a.artist.localeCompare(b.artist));
      case 'dateAdded':
        return base.sort((a, b) => b.addedAt - a.addedAt);
      case 'plays':
        return base.sort((a, b) => b.playCount - a.playCount);
    }
  }, [tracks, tab, sortBy]);

  const albums = useMemo(() => {
    const map = new Map<string, Track[]>();
    for (const t of tracks) {
      const arr = map.get(t.album) ?? [];
      arr.push(t);
      map.set(t.album, arr);
    }
    return Array.from(map.entries()).map(([name, list]) => ({
      name,
      artist: list[0].artist,
      count: list.length,
      artworkUrl: list[0].artworkUrl,
    }));
  }, [tracks]);

  const artists = useMemo(() => {
    const map = new Map<string, Track[]>();
    for (const t of tracks) {
      const arr = map.get(t.artist) ?? [];
      arr.push(t);
      map.set(t.artist, arr);
    }
    return Array.from(map.entries()).map(([name, list]) => ({
      name,
      count: list.length,
      artworkUrl: list[0].artworkUrl,
    }));
  }, [tracks]);

  const cycleSort = () => {
    setSortBy((prev) =>
      prev === 'name'
        ? 'artist'
        : prev === 'artist'
          ? 'dateAdded'
          : prev === 'dateAdded'
            ? 'plays'
            : 'name',
    );
  };

  const sortLabel =
    sortBy === 'name'
      ? 'Name'
      : sortBy === 'artist'
        ? 'Artist'
        : sortBy === 'dateAdded'
          ? 'Date added'
          : 'Most played';

  return (
    <div className="flex-1 flex flex-col min-h-0 overflow-hidden">
      <input
        ref={fileRef}
        type="file"
        accept="audio/*,.mp3,.flac,.wav,.aac,.m4a,.ogg,.opus,.lrc"
        multiple
        className="hidden"
        onChange={(e) => {
          if (e.target.files && e.target.files.length > 0) {
            void importAudioFiles(e.target.files);
          }
          e.target.value = '';
        }}
      />

      {/* Header */}
      <header className="px-5 pt-4 pb-3 flex items-start justify-between gap-3">
        <div>
          <h1 className="font-display text-[34px] leading-none font-bold text-white">
            Library
          </h1>
          <p className="mt-1.5 text-xs text-white/65 tabular-nums">
            {tracks.length.toLocaleString()} songs · {albumCount} albums · {artistCount} artists
          </p>
        </div>
        <div className="flex items-center gap-2">
          <GlassCircleButton
            size={42}
            aria-label="Import local audio files"
            onClick={() => fileRef.current?.click()}
          >
            <FolderPlus className="w-[18px] h-[18px]" />
          </GlassCircleButton>
          <GlassCircleButton
            size={42}
            aria-label="Search library"
            onClick={() => navigate('search')}
          >
            <Search className="w-[18px] h-[18px]" />
          </GlassCircleButton>
        </div>
      </header>

      {/* Pill Tabs */}
      <div className="px-5 pb-3 flex items-center gap-2 overflow-x-auto no-scrollbar">
        {(
          [
            { id: 'songs', label: 'Songs' },
            { id: 'albums', label: 'Albums' },
            { id: 'artists', label: 'Artists' },
            { id: 'favourites', label: 'Favourites' },
            { id: 'recent', label: 'Recent' },
          ] as const
        ).map((t) => {
          const active = tab === t.id;
          return (
            <button
              key={t.id}
              type="button"
              onClick={() => setTab(t.id)}
              style={
                active
                  ? { backgroundColor: skin.accent, color: accentInk }
                  : {
                      backgroundColor: 'rgba(255,255,255,0.08)',
                      color: '#FFFFFF',
                      border: '1px solid rgba(255,255,255,0.22)',
                    }
              }
              className="h-9 px-4 rounded-full text-xs font-medium whitespace-nowrap shrink-0 cursor-pointer transition-colors"
            >
              {t.label}
            </button>
          );
        })}
      </div>

      {/* Count + Sort Row */}
      <div className="px-5 pb-2 flex items-center justify-between">
        <span className="text-xs text-white/60 tabular-nums">
          {tab === 'albums'
            ? `${albums.length} albums`
            : tab === 'artists'
              ? `${artists.length} artists`
              : `${sortedTracks.length} songs`}
        </span>
        {(tab === 'songs' || tab === 'favourites') && (
          <button
            type="button"
            onClick={cycleSort}
            className="h-8 px-3.5 rounded-full bg-white/10 border border-white/22 text-xs text-white inline-flex items-center gap-1.5 cursor-pointer"
          >
            <ArrowUpDown className="w-3.5 h-3.5" /> Sort: {sortLabel}
          </button>
        )}
      </div>

      {/* Content */}
      <div className="flex-1 overflow-y-auto px-5 pb-4">
        {tracks.length === 0 ? (
          <div className="mt-8 p-6 rounded-3xl bg-white/6 border border-white/18 text-center space-y-4">
            <div className="space-y-1">
              <p className="text-sm font-semibold text-white">No phone songs added yet</p>
              <p className="text-xs text-white/60">
                Select MP3, FLAC, WAV, AAC/M4A or OGG files—or pick your Music folder. Embedded covers and ID3 tags load automatically.
              </p>
            </div>
            <div className="flex flex-wrap items-center justify-center gap-2">
              <LimePillButton onClick={() => fileRef.current?.click()}>
                <FolderPlus className="w-4 h-4" /> Select songs
              </LimePillButton>
              <LimePillButton variant="glass" onClick={() => void rescanLibrary()}>
                <RefreshCw className="w-4 h-4" /> Rescan folder
              </LimePillButton>
            </div>
          </div>
        ) : tab === 'albums' ? (
          <div className="grid grid-cols-2 gap-3.5 pt-2">
            {albums.map((al) => (
              <button
                key={al.name}
                type="button"
                onClick={() => navigate('album', { album: al.name })}
                className="text-left group cursor-pointer"
              >
                <div className="aspect-square rounded-[22px] overflow-hidden border border-white/15 bg-white/5">
                  <img
                    src={al.artworkUrl}
                    alt={al.name}
                    className="w-full h-full object-cover group-hover:scale-105 transition-transform"
                  />
                </div>
                <div className="mt-2 text-sm font-semibold text-white truncate">{al.name}</div>
                <div className="text-xs text-white/60 truncate">
                  {al.artist} · {al.count} songs
                </div>
              </button>
            ))}
          </div>
        ) : tab === 'artists' ? (
          <div className="grid grid-cols-2 gap-3.5 pt-2">
            {artists.map((ar) => (
              <button
                key={ar.name}
                type="button"
                onClick={() => navigate('artist', { artist: ar.name })}
                className="p-3 rounded-[24px] bg-white/6 border border-white/15 text-center cursor-pointer hover:bg-white/10 transition-colors"
              >
                <img
                  src={ar.artworkUrl}
                  alt={ar.name}
                  className="w-20 h-20 rounded-full object-cover mx-auto border border-white/20"
                />
                <div className="mt-2.5 text-sm font-semibold text-white truncate">{ar.name}</div>
                <div className="text-xs text-white/60">{ar.count} songs</div>
              </button>
            ))}
          </div>
        ) : (
          <div className="divide-y divide-white/8">
            {sortedTracks.map((t) => {
              const active = currentTrack?.id === t.id;
              return (
                <div key={t.id} className="h-[64px] flex items-center gap-3">
                  <button
                    type="button"
                    onClick={() =>
                      playTrack(
                        t.id,
                        sortedTracks.map((x) => x.id),
                      )
                    }
                    className="flex items-center gap-3 flex-1 min-w-0 text-left cursor-pointer"
                  >
                    <img
                      src={t.artworkUrl}
                      alt={t.title}
                      className="w-11 h-11 rounded-[14px] object-cover shrink-0 border border-white/15"
                    />
                    <div className="min-w-0 flex-1">
                      <div
                        className={`text-[14px] truncate ${
                          active ? 'font-bold' : 'font-semibold text-white'
                        }`}
                        style={active ? { color: skin.accent } : undefined}
                      >
                        {t.title}
                      </div>
                      <div className="text-xs text-white/60 truncate">
                        {t.artist} · {t.album}
                        {t.format === 'OGG' ? ' · OGG' : ''}
                      </div>
                    </div>
                  </button>
                  <span className="text-xs text-white/55 tabular-nums shrink-0">
                    {formatDuration(t.durationSec)}
                  </span>
                  <button
                    type="button"
                    aria-label={`More options for ${t.title}`}
                    onClick={() => setMenuTrack(t)}
                    className="w-9 h-9 rounded-full flex items-center justify-center text-white/60 hover:text-white cursor-pointer"
                  >
                    <MoreHorizontal className="w-4 h-4" />
                  </button>
                </div>
              );
            })}
          </div>
        )}
      </div>

      <TrackMenuModal track={menuTrack} onClose={() => setMenuTrack(null)} />
    </div>
  );
};

export const SearchScreen: React.FC = () => {
  const {
    tracks,
    recentSearches,
    addRecentSearch,
    playTrack,
    navigate,
    goBack,
    skin,
  } = useLulama();

  const [query, setQuery] = useState('');
  const [debouncedQuery, setDebouncedQuery] = useState('');

  useEffect(() => {
    const id = window.setTimeout(() => setDebouncedQuery(query.trim()), 150);
    return () => window.clearTimeout(id);
  }, [query]);

  const accentInk = pickContrastingText(skin.accent);

  const genreTiles = useMemo(() => {
    const map = new Map<string, { count: number; color: string }>();
    for (const t of tracks) {
      const prev = map.get(t.genre);
      if (prev) prev.count += 1;
      else map.set(t.genre, { count: 1, color: t.palette.vibrant });
    }
    return Array.from(map.entries()).map(([genre, info]) => ({
      genre,
      ...info,
    }));
  }, [tracks]);

  const hiResTracks = useMemo(
    () => tracks.filter((t) => t.format === 'FLAC' || t.format === 'WAV'),
    [tracks],
  );

  const results = useMemo(() => {
    if (!debouncedQuery) return [];
    const q = debouncedQuery.toLowerCase();
    return tracks
      .map((t) => ({
        track: t,
        score: Math.max(
          fuzzyScore(q, t.title),
          fuzzyScore(q, t.artist) * 0.95,
          fuzzyScore(q, t.album) * 0.9,
          fuzzyScore(q, t.genre) * 0.85,
        ),
      }))
      .filter((item) => item.score >= 0.45)
      .sort((a, b) => b.score - a.score);
  }, [debouncedQuery, tracks]);

  return (
    <div className="flex-1 flex flex-col min-h-0 overflow-y-auto px-5 pt-4 pb-6">
      {/* Header */}
      <header className="flex items-center gap-3 mb-4">
        <GlassCircleButton size={42} aria-label="Back" onClick={goBack}>
          <ChevronLeft className="w-5 h-5" />
        </GlassCircleButton>
        <h1 className="font-display text-[32px] font-bold text-white">Search</h1>
      </header>

      {/* Glass Search Field + Lime Mic */}
      <div className="h-[54px] rounded-full bg-white/10 border border-white/25 backdrop-blur-lg pl-4 pr-1.5 flex items-center gap-2.5">
        <Search className="w-4 h-4 text-white/60 shrink-0" />
        <input
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          onKeyDown={(e) => {
            if (e.key === 'Enter' && query.trim()) addRecentSearch(query.trim());
          }}
          aria-label="Search songs, artists, albums"
          placeholder="Songs, artists, albums"
          className="flex-1 bg-transparent text-sm text-white placeholder:text-white/50 focus:outline-none"
        />
        {query && (
          <button
            type="button"
            aria-label="Clear search"
            onClick={() => setQuery('')}
            className="w-8 h-8 rounded-full flex items-center justify-center text-white/65 hover:text-white cursor-pointer"
          >
            <X className="w-4 h-4" />
          </button>
        )}
        <button
          type="button"
          aria-label="Open voice control"
          onClick={() => navigate('voice')}
          style={{ backgroundColor: skin.accent, color: accentInk }}
          className="w-10 h-10 rounded-full flex items-center justify-center shrink-0 cursor-pointer"
        >
          <Mic className="w-4 h-4" />
        </button>
      </div>

      {!debouncedQuery ? (
        <div className="mt-6 space-y-6">
          {/* Recent Searches */}
          {recentSearches.length > 0 && (
            <div>
              <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2.5">
                RECENT SEARCHES
              </h2>
              <div className="flex flex-wrap gap-2">
                {recentSearches.map((term) => (
                  <button
                    key={term}
                    type="button"
                    onClick={() => setQuery(term)}
                    className="h-9 px-4 rounded-full bg-white/8 border border-white/22 text-xs text-white hover:bg-white/15 cursor-pointer"
                  >
                    {term}
                  </button>
                ))}
              </div>
            </div>
          )}

          {/* Browse Your Library */}
          <div>
            <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-3">
              BROWSE YOUR LIBRARY
            </h2>
            <div className="grid grid-cols-2 gap-3">
              {genreTiles.slice(0, 2).map((tile) => (
                <button
                  key={tile.genre}
                  type="button"
                  onClick={() => setQuery(tile.genre)}
                  style={{
                    background: `linear-gradient(135deg, ${rgbaFromHex(tile.color, 0.85)} 0%, rgba(12,16,24,0.9) 100%)`,
                  }}
                  className="h-32 rounded-[24px] p-4 border border-white/15 text-left flex flex-col justify-between cursor-pointer hover:scale-[1.01] transition-transform"
                >
                  <span className="text-xs text-white/75 tabular-nums">
                    {tile.count} songs
                  </span>
                  <span className="font-display text-lg font-semibold text-white">
                    {tile.genre}
                  </span>
                </button>
              ))}
              <button
                type="button"
                onClick={() => navigate('library')}
                style={{
                  background: 'linear-gradient(135deg, #6F54D9 0%, #2B1F5C 100%)',
                }}
                className="h-32 rounded-[24px] p-4 border border-white/15 text-left flex flex-col justify-between cursor-pointer hover:scale-[1.01] transition-transform"
              >
                <span className="text-xs text-white/75 tabular-nums">
                  {new Set(tracks.map((t) => t.album)).size} albums
                </span>
                <span className="font-display text-lg font-semibold text-white">
                  Albums
                </span>
              </button>
              <button
                type="button"
                onClick={() => {
                  if (hiResTracks[0]) {
                    playTrack(
                      hiResTracks[0].id,
                      hiResTracks.map((t) => t.id),
                    );
                  }
                }}
                className="h-32 rounded-[24px] p-4 bg-white/8 border border-white/15 text-left flex flex-col justify-between cursor-pointer hover:bg-white/12 transition-colors"
              >
                <span className="text-xs text-white/75">
                  FLAC · 24-bit ({hiResTracks.length})
                </span>
                <span className="font-display text-lg font-semibold text-white">
                  Hi-Res
                </span>
              </button>
            </div>
            <p className="mt-3 text-[11px] text-white/50">
              Genres come from your songs&apos; own tags.
            </p>
          </div>
        </div>
      ) : results.length === 0 ? (
        <div className="mt-12 text-center">
          <p className="text-sm text-white/75">
            Nothing in your library matches &ldquo;{debouncedQuery}&rdquo;.
          </p>
        </div>
      ) : (
        <div className="mt-5 divide-y divide-white/8">
          {results.map(({ track }) => (
            <button
              key={track.id}
              type="button"
              onClick={() => {
                addRecentSearch(debouncedQuery);
                playTrack(track.id);
              }}
              className="w-full h-16 flex items-center gap-3 text-left hover:bg-white/5 px-1 rounded-xl cursor-pointer"
            >
              <img
                src={track.artworkUrl}
                alt={track.title}
                className="w-11 h-11 rounded-xl object-cover shrink-0"
              />
              <div className="min-w-0 flex-1">
                <div className="text-sm font-semibold text-white truncate">
                  {track.title}
                </div>
                <div className="text-xs text-white/60 truncate">
                  {track.artist} · {track.album}
                </div>
              </div>
              <span className="text-xs text-white/50 tabular-nums">
                {formatDuration(track.durationSec)}
              </span>
            </button>
          ))}
        </div>
      )}
    </div>
  );
};
