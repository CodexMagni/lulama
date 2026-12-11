import React, { useEffect, useRef, useState } from 'react';
import { Mic, Pause, Play, SkipBack, SkipForward, X } from 'lucide-react';
import { audioEngine } from '../audio/audioEngine';
import { rgbaFromHex } from '../core/atmosphere';
import { formatDuration } from '../core/durationFormat';
import { useLulama } from '../state/LulamaContext';

/**
 * Notch / Dynamic Island / Punch-hole / Classic-notch / Floating pill music display.
 * Hidden on Now Playing. Tap -> springs open into a control card. Long-press -> Voice.
 */
export const IslandPill: React.FC = () => {
  const {
    screen,
    settings,
    currentTrack,
    isPlaying,
    positionSec,
    togglePlayPause,
    nextTrack,
    prevTrack,
    navigate,
    skin,
    sleepTimer,
  } = useLulama();

  const [expanded, setExpanded] = useState(false);
  const [bars, setBars] = useState<[number, number, number, number]>([0.3, 0.7, 0.5, 0.35]);
  const longPressRef = useRef<number | null>(null);

  useEffect(() => {
    if (!isPlaying) return;
    const id = window.setInterval(() => {
      setBars(audioEngine.getLiveBars());
    }, 140);
    return () => window.clearInterval(id);
  }, [isPlaying]);

  if (
    !settings.notchMusicPill ||
    screen === 'nowPlaying' ||
    screen === 'splash' ||
    screen === 'onboarding' ||
    screen === 'lockMode' ||
    screen === 'landscape'
  ) {
    return null;
  }

  if (!currentTrack) return null;

  const progress = Math.max(
    0,
    Math.min(1, positionSec / Math.max(1, currentTrack.durationSec)),
  );
  const remainingSec = Math.max(0, currentTrack.durationSec - positionSec);

  const handlePointerDown = () => {
    longPressRef.current = window.setTimeout(() => {
      longPressRef.current = null;
      navigate('voice');
    }, 520);
  };

  const handlePointerUp = () => {
    if (longPressRef.current !== null) {
      window.clearTimeout(longPressRef.current);
      longPressRef.current = null;
    }
  };

  if (expanded) {
    return (
      <div className="px-4 pt-2 pb-1 z-40">
        <div
          className="w-full rounded-[28px] p-3.5 shadow-2xl backdrop-blur-xl transition-all duration-300"
          style={{
            backgroundColor: 'rgba(20, 11, 29, 0.94)',
            border: '1px solid rgba(255, 229, 214, 0.24)',
          }}
        >
          <div className="flex items-center gap-3">
            <img
              src={currentTrack.artworkUrl}
              alt={currentTrack.title}
              className="w-11 h-11 rounded-2xl object-cover shrink-0 border border-white/15"
            />
            <div className="min-w-0 flex-1">
              <div className="text-sm font-semibold text-[#FFF9F6] truncate">
                {currentTrack.title}
              </div>
              <div className="text-xs text-[#E5D9F2]/65 truncate">
                {currentTrack.artist}
                {sleepTimer.active && (
                  <> · sleep in {Math.ceil(sleepTimer.remainingSec / 60)}m</>
                )}
              </div>
            </div>
            <div className="flex items-center gap-1">
              <button
                type="button"
                aria-label="Island previous song"
                onClick={prevTrack}
                className="w-9 h-9 rounded-full flex items-center justify-center text-white/80 hover:bg-white/10 cursor-pointer"
              >
                <SkipBack className="w-4 h-4" />
              </button>
              <button
                type="button"
                aria-label={isPlaying ? 'Island pause' : 'Island play'}
                onClick={togglePlayPause}
                style={{
                  backgroundColor: '#FFF8F4',
                  color: '#140B1C',
                  boxShadow: `0 4px 14px ${rgbaFromHex(skin.accent, 0.35)}`,
                }}
                className="w-9 h-9 rounded-full flex items-center justify-center cursor-pointer"
              >
                {isPlaying ? (
                  <Pause className="w-4 h-4 fill-current" />
                ) : (
                  <Play className="w-4 h-4 fill-current ml-0.5" />
                )}
              </button>
              <button
                type="button"
                aria-label="Island next song"
                onClick={nextTrack}
                className="w-9 h-9 rounded-full flex items-center justify-center text-white/80 hover:bg-white/10 cursor-pointer"
              >
                <SkipForward className="w-4 h-4" />
              </button>
              <button
                type="button"
                aria-label="Open voice control"
                onClick={() => navigate('voice')}
                className="w-9 h-9 rounded-full flex items-center justify-center text-white/75 hover:bg-white/10 cursor-pointer"
              >
                <Mic className="w-4 h-4" />
              </button>
              <button
                type="button"
                aria-label="Collapse notch pill"
                onClick={() => setExpanded(false)}
                className="w-8 h-8 rounded-full flex items-center justify-center text-white/55 hover:text-white cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
          </div>
          <div className="mt-2.5 h-1 rounded-full bg-white/15 overflow-hidden">
            <div
              className="h-full rounded-full transition-all duration-300"
              style={{
                width: `${progress * 100}%`,
                background: `linear-gradient(90deg, ${skin.glow}, ${skin.accent})`,
              }}
            />
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="flex justify-center pt-2 pb-1 z-40">
      <button
        type="button"
        aria-label={`Notch music pill: ${currentTrack.title}. Tap to expand, hold for voice.`}
        onClick={() => setExpanded(true)}
        onPointerDown={handlePointerDown}
        onPointerUp={handlePointerUp}
        onPointerLeave={handlePointerUp}
        style={{
          backgroundColor: 'rgba(16, 9, 23, 0.92)',
          border: '1px solid rgba(255, 229, 214, 0.22)',
        }}
        className="group relative flex items-center gap-2.5 px-2.5 py-1.5 rounded-full shadow-lg transition-transform duration-150 active:scale-95 cursor-pointer"
      >
        {settings.cutoutType === 'punch-hole' ? (
          <>
            <div className="relative w-6 h-6 flex items-center justify-center">
              <svg className="w-6 h-6 -rotate-90" viewBox="0 0 24 24">
                <circle
                  cx="12"
                  cy="12"
                  r="10"
                  fill="#120A19"
                  stroke="rgba(255,229,214,0.2)"
                  strokeWidth="2"
                />
                <circle
                  cx="12"
                  cy="12"
                  r="10"
                  fill="none"
                  stroke={skin.accent}
                  strokeWidth="2"
                  strokeDasharray={62.8}
                  strokeDashoffset={62.8 * (1 - progress)}
                />
              </svg>
              <span className="absolute w-2.5 h-2.5 rounded-full bg-[#120A19]" />
            </div>
            <span className="text-[11px] font-medium text-[#FFF9F6]/90 max-w-[120px] truncate">
              {currentTrack.title}
            </span>
          </>
        ) : settings.cutoutType === 'classic-notch' ? (
          <>
            <img
              src={currentTrack.artworkUrl}
              alt=""
              className="w-4 h-4 rounded-full object-cover"
            />
            <span className="text-[11px] font-medium text-[#FFF9F6]/90 max-w-[90px] truncate">
              {currentTrack.title}
            </span>
            <span className="w-10 h-3 rounded-full bg-black/80 border border-white/10" aria-hidden="true" />
            <span className="text-[11px] tabular-nums font-medium" style={{ color: skin.accent }}>
              −{formatDuration(remainingSec)}
            </span>
          </>
        ) : (
          <>
            <img
              src={currentTrack.artworkUrl}
              alt=""
              className="w-5 h-5 rounded-full object-cover"
            />
            <span className="w-12 h-3.5 rounded-full bg-black/85 border border-white/10" aria-hidden="true" />
            <div className="flex items-end gap-[2px] h-3.5 px-0.5" aria-hidden="true">
              {bars.map((b, idx) => (
                <span
                  key={idx}
                  className="w-[2.5px] rounded-full transition-all duration-150"
                  style={{
                    height: `${Math.round(b * 14)}px`,
                    backgroundColor: isPlaying ? skin.accent : 'rgba(255,248,244,0.45)',
                  }}
                />
              ))}
            </div>
          </>
        )}
      </button>
    </div>
  );
};
