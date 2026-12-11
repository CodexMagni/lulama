import React, { useState } from 'react';
import {
  ArrowDown,
  ArrowUp,
  BookmarkPlus,
  ChevronDown,
  SkipForward,
  X,
} from 'lucide-react';
import { GlassCircleButton } from '../components/GlassUI';
import { EmptyLibraryStage } from '../components/PhoneMusicPicker';
import { rgbaFromHex } from '../core/atmosphere';
import { formatDuration, formatTrackIndex } from '../core/durationFormat';
import { useLulama } from '../state/LulamaContext';

export const QueueScreen: React.FC = () => {
  const {
    currentTrack,
    currentQueueIndex,
    upNextTracks,
    playTrack,
    nextTrack,
    removeQueueItem,
    reorderQueueItem,
    clearQueueAfterCurrent,
    saveQueueAsPlaylist,
    goBack,
    skin,
  } = useLulama();

  const [snap, setSnap] = useState<'peek' | 'half' | 'full'>('half');
  const [savingPl, setSavingPl] = useState(false);
  const [plName, setPlName] = useState('Up Next Mix');
  const [dragStartX, setDragStartX] = useState<number | null>(null);

  if (!currentTrack) {
    return (
      <EmptyLibraryStage
        title="Queue is empty"
        subtitle="Select songs or a Music folder from your phone to build your Up Next queue."
      />
    );
  }

  const deckThree = upNextTracks.slice(0, 3);
  const laterList = upNextTracks.slice(1);

  return (
    <div className="flex-1 flex flex-col min-h-0 overflow-hidden">
      {/* Top Current Song Hero */}
      <div
        className={`relative px-5 pt-4 transition-all duration-300 ${
          snap === 'full' ? 'pb-3' : 'pb-6'
        }`}
      >
        <div className="flex items-center justify-between">
          <GlassCircleButton size={42} aria-label="Close queue" onClick={goBack}>
            <ChevronDown className="w-5 h-5" />
          </GlassCircleButton>
          <span className="text-base font-medium text-[#FFF9F6]">
            Up <span className="font-editorial text-xl text-[#FFBE98]">Next</span>
          </span>
          <GlassCircleButton
            size={42}
            aria-label="Save queue as playlist"
            onClick={() => setSavingPl((v) => !v)}
          >
            <BookmarkPlus className="w-4 h-4" />
          </GlassCircleButton>
        </div>

        {snap !== 'full' && (
          <div className="mt-5">
            <span className="inline-block px-3 py-1 rounded-full bg-white/10 border border-[#FFE5D6]/20 text-[11px] font-medium text-[#FFBE98]">
              Now playing
            </span>
            <h1 className="mt-2 font-display text-[32px] leading-[1.08] font-bold text-[#FFF9F6] truncate">
              {currentTrack.title}
            </h1>
            <p className="text-sm text-[#E5D9F2]/75 truncate">{currentTrack.artist}</p>
          </div>
        )}
      </div>

      {/* Frosted Plum Drawer */}
      <div
        className="flex-1 rounded-t-[34px] border-t border-[#FFE5D6]/22 px-5 pt-3 pb-4 flex flex-col min-h-0"
        style={{
          backgroundColor: 'rgba(26, 14, 38, 0.82)',
          backdropFilter: 'blur(28px)',
          WebkitBackdropFilter: 'blur(28px)',
        }}
      >
        {/* Snap handle */}
        <button
          type="button"
          aria-label="Cycle queue drawer height"
          onClick={() =>
            setSnap((s) => (s === 'peek' ? 'half' : s === 'half' ? 'full' : 'peek'))
          }
          className="mx-auto w-12 h-4 flex items-center justify-center cursor-pointer"
        >
          <span className="w-10 h-1 rounded-full bg-[#FFE5D6]/35" />
        </button>

        {/* Up next header */}
        <div className="mt-1 flex items-center justify-between">
          <h2 className="font-display text-xl font-semibold text-[#FFF9F6]">
            Queue deck
          </h2>
          <span className="text-xs text-[#E5D9F2]/60 tabular-nums">
            {upNextTracks.length} in queue
          </span>
        </div>

        {savingPl && (
          <div className="mt-3 p-3 rounded-2xl bg-white/8 border border-[#FFE5D6]/20 flex items-center gap-2">
            <input
              value={plName}
              onChange={(e) => setPlName(e.target.value)}
              aria-label="New playlist name"
              className="flex-1 h-9 px-3 rounded-full bg-[#120A19]/60 border border-[#FFE5D6]/20 text-sm text-[#FFF9F6] focus:outline-none focus:border-[#FFBE98]"
            />
            <button
              type="button"
              onClick={() => {
                saveQueueAsPlaylist(plName);
                setSavingPl(false);
              }}
              style={{ backgroundColor: '#FFF8F4', color: '#140B1C' }}
              className="h-9 px-4 rounded-full text-xs font-semibold cursor-pointer"
            >
              Save
            </button>
          </div>
        )}

        {/* Stacked Deck of Next 3 */}
        {deckThree.length > 0 ? (
          <div className="mt-6 relative h-[132px] shrink-0">
            {[...deckThree].reverse().map((track, revIdx) => {
              const stackIdx = deckThree.length - 1 - revIdx;
              const isFront = stackIdx === 0;
              const offsetY = stackIdx * -14;
              const insetX = stackIdx * 14;
              const opacity = stackIdx === 0 ? 1 : stackIdx === 1 ? 0.72 : 0.44;
              return (
                <div
                  key={track.id}
                  onPointerDown={
                    isFront ? (e) => setDragStartX(e.clientX) : undefined
                  }
                  onPointerUp={
                    isFront
                      ? (e) => {
                          if (dragStartX !== null && Math.abs(e.clientX - dragStartX) > 48) {
                            nextTrack();
                          }
                          setDragStartX(null);
                        }
                      : undefined
                  }
                  style={{
                    transform: `translateY(${offsetY}px)`,
                    left: insetX,
                    right: insetX,
                    opacity,
                    background: isFront
                      ? `linear-gradient(135deg, rgba(44, 24, 64, 0.92) 0%, rgba(28, 15, 42, 0.95) 100%)`
                      : rgbaFromHex(skin.glow, 0.36),
                    backdropFilter: 'blur(22px)',
                    WebkitBackdropFilter: 'blur(22px)',
                  }}
                  className="absolute top-2 h-[112px] rounded-[26px] border border-[#FFE5D6]/24 p-3 flex items-center gap-3.5 shadow-2xl transition-all duration-300"
                >
                  <img
                    src={track.artworkUrl}
                    alt={track.title}
                    className={`w-[86px] h-[86px] rounded-[18px] object-cover shrink-0 ${
                      isFront ? '' : 'opacity-25'
                    }`}
                  />
                  <div className={`min-w-0 flex-1 ${isFront ? '' : 'opacity-0'}`}>
                    <div className="text-[10px] uppercase tracking-[0.16em] text-[#FFBE98]">
                      NEXT
                    </div>
                    <div className="font-display text-lg font-semibold text-[#FFF9F6] truncate">
                      {track.title}
                    </div>
                    <div className="text-xs text-[#E5D9F2]/70 truncate tabular-nums">
                      {track.artist} · {formatDuration(track.durationSec)}
                    </div>
                  </div>
                  {isFront && (
                    <button
                      type="button"
                      aria-label={`Play next song: ${track.title}`}
                      onClick={nextTrack}
                      style={{
                        backgroundColor: '#FFF8F4',
                        color: '#140B1C',
                        boxShadow: `0 6px 20px ${rgbaFromHex(skin.accent, 0.32)}`,
                      }}
                      className="w-11 h-11 rounded-full flex items-center justify-center shrink-0 cursor-pointer transition-transform active:scale-95"
                    >
                      <SkipForward className="w-5 h-5" />
                    </button>
                  )}
                </div>
              );
            })}
          </div>
        ) : (
          <div className="mt-4 py-6 rounded-2xl bg-white/5 border border-[#FFE5D6]/12 text-center text-sm text-[#E5D9F2]/60">
            End of queue. Add songs from Library.
          </div>
        )}

        {deckThree.length > 0 && (
          <p className="mt-2 text-center text-[11px] text-[#E5D9F2]/50">
            Swipe the card away to play the next song
          </p>
        )}

        {/* Later list */}
        {snap !== 'peek' && (
          <div className="mt-4 flex-1 flex flex-col min-h-0">
            <div className="flex items-center justify-between pb-2">
              <span className="text-[11px] uppercase tracking-[0.16em] text-[#E5D9F2]/55">
                LATER
              </span>
              <button
                type="button"
                onClick={clearQueueAfterCurrent}
                className="h-8 px-3.5 rounded-full bg-white/8 border border-[#FFE5D6]/20 text-xs text-[#FFF9F6] cursor-pointer hover:bg-white/14"
              >
                Clear queue
              </button>
            </div>
            <div className="flex-1 overflow-y-auto divide-y divide-white/8 pr-1">
              {laterList.map((t, idx) => {
                const actualQueueIdx = currentQueueIndex + 2 + idx;
                return (
                  <div
                    key={`${t.id}-${actualQueueIdx}`}
                    className="h-14 flex items-center gap-3"
                  >
                    <span className="w-6 text-xs text-[#E5D9F2]/45 tabular-nums">
                      {formatTrackIndex(idx + 1)}
                    </span>
                    <button
                      type="button"
                      onClick={() => playTrack(t.id)}
                      className="flex items-center gap-3 flex-1 min-w-0 text-left cursor-pointer"
                    >
                      <img
                        src={t.artworkUrl}
                        alt={t.title}
                        className="w-10 h-10 rounded-xl object-cover shrink-0"
                      />
                      <div className="min-w-0 flex-1">
                        <div className="text-sm font-medium text-[#FFF9F6] truncate">
                          {t.title}
                        </div>
                        <div className="text-xs text-[#E5D9F2]/60 truncate">{t.artist}</div>
                      </div>
                    </button>
                    <div className="flex items-center gap-0.5 shrink-0">
                      {idx > 0 && (
                        <button
                          type="button"
                          aria-label={`Move ${t.title} up`}
                          onClick={() =>
                            reorderQueueItem(actualQueueIdx, actualQueueIdx - 1)
                          }
                          className="w-8 h-8 rounded-full flex items-center justify-center text-[#E5D9F2]/55 hover:text-[#FFF9F6] cursor-pointer"
                        >
                          <ArrowUp className="w-3.5 h-3.5" />
                        </button>
                      )}
                      {idx < laterList.length - 1 && (
                        <button
                          type="button"
                          aria-label={`Move ${t.title} down`}
                          onClick={() =>
                            reorderQueueItem(actualQueueIdx, actualQueueIdx + 1)
                          }
                          className="w-8 h-8 rounded-full flex items-center justify-center text-[#E5D9F2]/55 hover:text-[#FFF9F6] cursor-pointer"
                        >
                          <ArrowDown className="w-3.5 h-3.5" />
                        </button>
                      )}
                      <button
                        type="button"
                        aria-label={`Remove ${t.title} from queue`}
                        onClick={() => removeQueueItem(actualQueueIdx)}
                        className="w-8 h-8 rounded-full flex items-center justify-center text-[#E5D9F2]/60 hover:text-[#FFF9F6] cursor-pointer"
                      >
                        <X className="w-4 h-4" />
                      </button>
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        )}
      </div>
    </div>
  );
};
