import React, { useMemo, useState } from 'react';
import { BarChart2, Clock, Heart, Play, Plus, Trash2 } from 'lucide-react';
import { LimePillButton } from '../components/GlassUI';
import { pickContrastingText } from '../core/atmosphere';
import { DEFAULT_PERSON_ART } from '../core/brand';
import { formatMinutes } from '../core/durationFormat';
import { useLulama } from '../state/LulamaContext';

export const PlaylistsScreen: React.FC = () => {
  const {
    tracks,
    playlists,
    createPlaylist,
    deletePlaylist,
    playTrack,
    skin,
  } = useLulama();

  const [creating, setCreating] = useState(false);
  const [newName, setNewName] = useState('');
  const [selectedPlaylistId, setSelectedPlaylistId] = useState<string | null>(null);

  const accentInk = pickContrastingText(skin.accent);

  const neverPlayed = useMemo(() => tracks.filter((t) => t.playCount === 0), [tracks]);
  const mostPlayed = useMemo(
    () => [...tracks].filter((t) => t.playCount > 0).sort((a, b) => b.playCount - a.playCount),
    [tracks],
  );
  const likedTracks = useMemo(() => tracks.filter((t) => t.liked), [tracks]);

  const activePlaylist = playlists.find((p) => p.id === selectedPlaylistId) ?? null;

  const handleCreate = () => {
    if (!newName.trim()) return;
    createPlaylist(newName.trim(), []);
    setNewName('');
    setCreating(false);
  };

  return (
    <div className="flex-1 flex flex-col min-h-0 overflow-y-auto px-5 pt-4 pb-6">
      <header className="flex items-center justify-between gap-3">
        <h1 className="font-display text-[34px] font-bold text-white">Playlists</h1>
        <LimePillButton onClick={() => setCreating((v) => !v)}>
          <Plus className="w-4 h-4" /> New
        </LimePillButton>
      </header>

      {creating && (
        <div className="mt-4 p-3.5 rounded-2xl bg-white/10 border border-white/25 flex items-center gap-2">
          <input
            value={newName}
            onChange={(e) => setNewName(e.target.value)}
            onKeyDown={(e) => {
              if (e.key === 'Enter') handleCreate();
            }}
            placeholder="Playlist name..."
            aria-label="New playlist name"
            className="flex-1 h-10 px-3 rounded-xl bg-black/40 border border-white/20 text-sm text-white focus:outline-none"
          />
          <LimePillButton onClick={handleCreate}>Create</LimePillButton>
        </div>
      )}

      {/* Smart Lists */}
      <section className="mt-6">
        <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-3">
          SMART LISTS · BUILT FROM YOUR LISTENING
        </h2>
        <div className="grid grid-cols-3 gap-2.5">
          <button
            type="button"
            onClick={() => {
              if (neverPlayed[0]) {
                playTrack(
                  neverPlayed[0].id,
                  neverPlayed.map((t) => t.id),
                );
              }
            }}
            className="h-28 rounded-[22px] p-3 bg-white/8 border border-white/20 text-left flex flex-col justify-between cursor-pointer hover:bg-white/12"
          >
            <Clock className="w-4 h-4 text-white/75" />
            <div>
              <div className="text-xs font-semibold text-white leading-tight">
                Never played
              </div>
              <div className="text-[11px] text-white/60 tabular-nums mt-0.5">
                {neverPlayed.length} songs
              </div>
            </div>
          </button>

          <button
            type="button"
            onClick={() => {
              if (mostPlayed[0]) {
                playTrack(
                  mostPlayed[0].id,
                  mostPlayed.map((t) => t.id),
                );
              }
            }}
            className="h-28 rounded-[22px] p-3 bg-white/8 border border-white/20 text-left flex flex-col justify-between cursor-pointer hover:bg-white/12"
          >
            <BarChart2 className="w-4 h-4 text-white/75" />
            <div>
              <div className="text-xs font-semibold text-white leading-tight">
                Most played
              </div>
              <div className="text-[11px] text-white/60 tabular-nums mt-0.5">
                {mostPlayed.length} songs
              </div>
            </div>
          </button>

          <button
            type="button"
            onClick={() => {
              if (likedTracks[0]) {
                playTrack(
                  likedTracks[0].id,
                  likedTracks.map((t) => t.id),
                );
              }
            }}
            style={{ backgroundColor: skin.accent, color: accentInk }}
            className="h-28 rounded-[22px] p-3 text-left flex flex-col justify-between cursor-pointer transition-transform active:scale-95"
          >
            <Heart className="w-4 h-4 fill-current" />
            <div>
              <div className="text-xs font-bold leading-tight">Liked</div>
              <div className="text-[11px] opacity-80 tabular-nums mt-0.5">
                {likedTracks.length} songs
              </div>
            </div>
          </button>
        </div>
      </section>

      {/* User Playlists */}
      <section className="mt-7">
        <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2">
          YOUR PLAYLISTS · {playlists.length}
        </h2>
        <div className="divide-y divide-white/8">
          {playlists.length === 0 && (
            <div className="mt-2 p-5 rounded-3xl bg-white/5 border border-white/15 text-center space-y-2">
              <p className="text-sm font-medium text-white/80">No playlists created yet</p>
              <p className="text-xs text-white/55">
                Tap &ldquo;+ New&rdquo; above or save your Up Next queue to make a playlist from your phone&apos;s music.
              </p>
            </div>
          )}
          {playlists.map((pl) => {
            const plTracks = pl.trackIds
              .map((id) => tracks.find((t) => t.id === id))
              .filter((t): t is NonNullable<typeof t> => Boolean(t));
            const totalSec = plTracks.reduce((acc, t) => acc + t.durationSec, 0);
            const covers = [0, 1, 2, 3].map(
              (i) =>
                plTracks[i % Math.max(1, plTracks.length)]?.artworkUrl ??
                tracks[0]?.artworkUrl ??
                DEFAULT_PERSON_ART,
            );
            const expanded = activePlaylist?.id === pl.id;

            return (
              <div key={pl.id} className="py-3">
                <div className="flex items-center gap-3.5">
                  {/* 2x2 Mosaic */}
                  <button
                    type="button"
                    onClick={() =>
                      setSelectedPlaylistId(expanded ? null : pl.id)
                    }
                    className="w-14 h-14 rounded-2xl overflow-hidden grid grid-cols-2 grid-rows-2 border border-white/15 shrink-0 cursor-pointer"
                  >
                    {covers.map((src, idx) => (
                      <img key={idx} src={src} alt="" className="w-full h-full object-cover" />
                    ))}
                  </button>
                  <button
                    type="button"
                    onClick={() =>
                      setSelectedPlaylistId(expanded ? null : pl.id)
                    }
                    className="flex-1 min-w-0 text-left cursor-pointer"
                  >
                    <div className="text-[15px] font-semibold text-white truncate">
                      {pl.name}
                    </div>
                    <div className="text-xs text-white/60 tabular-nums">
                      {plTracks.length} songs · {formatMinutes(totalSec)} min
                    </div>
                  </button>
                  <button
                    type="button"
                    aria-label={`Play ${pl.name}`}
                    onClick={() => {
                      if (plTracks[0]) {
                        playTrack(
                          plTracks[0].id,
                          plTracks.map((t) => t.id),
                        );
                      }
                    }}
                    className="w-10 h-10 rounded-full bg-white/10 border border-white/25 flex items-center justify-center text-white cursor-pointer hover:bg-white/20"
                  >
                    <Play className="w-4 h-4 fill-current ml-0.5" />
                  </button>
                  <button
                    type="button"
                    aria-label={`Delete playlist ${pl.name}`}
                    onClick={() => deletePlaylist(pl.id)}
                    className="w-9 h-9 rounded-full flex items-center justify-center text-white/50 hover:text-white cursor-pointer"
                  >
                    <Trash2 className="w-4 h-4" />
                  </button>
                </div>

                {expanded && plTracks.length > 0 && (
                  <div className="mt-3 pl-4 border-l border-white/15 space-y-1.5">
                    {plTracks.map((t) => (
                      <button
                        key={t.id}
                        type="button"
                        onClick={() =>
                          playTrack(
                            t.id,
                            plTracks.map((x) => x.id),
                          )
                        }
                        className="w-full flex items-center justify-between py-1 text-xs text-white/80 hover:text-white cursor-pointer"
                      >
                        <span className="truncate">{t.title} — {t.artist}</span>
                      </button>
                    ))}
                  </div>
                )}
              </div>
            );
          })}
        </div>
      </section>
    </div>
  );
};
