import React, { useRef, useState } from 'react';
import {
  ChevronDown,
  Heart,
  ListMusic,
  Pause,
  Play,
  Repeat,
  Repeat1,
  Shuffle,
  SkipBack,
  SkipForward,
  Volume2,
  VolumeX,
} from 'lucide-react';
import { ArcSeekBar } from '../components/ArcSeekBar';
import { GlassCircleButton } from '../components/GlassUI';
import { EmptyLibraryStage } from '../components/PhoneMusicPicker';
import { pickContrastingText, rgbaFromHex } from '../core/atmosphere';
import { formatDuration } from '../core/durationFormat';
import {
  applySeekClamp,
  computeHoldSeekStep,
  formatHoldBubble,
  HOLD_DETECT_MS,
  HOLD_TICK_MS,
} from '../core/holdSeek';
import { useLulama } from '../state/LulamaContext';

export const NowPlayingScreen: React.FC = () => {
  const {
    currentTrack,
    isPlaying,
    positionSec,
    togglePlayPause,
    stopPlayback,
    nextTrack,
    prevTrack,
    seekTo,
    toggleLikeTrack,
    shuffle,
    toggleShuffle,
    repeatMode,
    cycleRepeat,
    upNextTracks,
    navigate,
    goBack,
    skin,
    settings,
    atmosphereGlow,
    volume,
    muted,
    setVolumePercent,
    toggleMute,
  } = useLulama();

  const [holdBubble, setHoldBubble] = useState<string | null>(null);
  const [tapFeedback, setTapFeedback] = useState<string | null>(null);
  const holdTimerRef = useRef<number | null>(null);
  const holdIntervalRef = useRef<number | null>(null);
  const didHoldRef = useRef<boolean>(false);
  const playHoldTimerRef = useRef<number | null>(null);
  const swipeStartRef = useRef<{ x: number; y: number } | null>(null);
  const lastTapRef = useRef<{ time: number; side: 'left' | 'right' } | null>(null);

  if (!currentTrack) {
    return (
      <EmptyLibraryStage
        title="No song playing"
        subtitle="Select songs or a Music folder from your phone to launch Now Playing."
      />
    );
  }

  const accentInk = pickContrastingText(skin.accent);
  const progressPct = Math.max(
    0,
    Math.min(100, (positionSec / Math.max(1, currentTrack.durationSec)) * 100),
  );

  // Hold-to-seek handler (350ms detect, +step every 250ms, 2x after 2s)
  const startHoldSeek = (direction: 1 | -1) => {
    didHoldRef.current = false;
    const startedAt = Date.now();
    let accumulated = 0;
    let simulatedPos = positionSec;

    holdTimerRef.current = window.setTimeout(() => {
      didHoldRef.current = true;
      holdIntervalRef.current = window.setInterval(() => {
        const elapsed = Date.now() - startedAt;
        const step = computeHoldSeekStep(elapsed, settings.holdSeekStepSec);
        if (step > 0) {
          const delta = step * direction;
          accumulated += delta;
          simulatedPos = applySeekClamp(simulatedPos, delta, currentTrack.durationSec);
          setHoldBubble(formatHoldBubble(accumulated, simulatedPos));
          seekTo(simulatedPos);
          if (navigator.vibrate) navigator.vibrate(10);
        }
      }, HOLD_TICK_MS);
    }, HOLD_DETECT_MS);
  };

  const endHoldSeek = (direction: 1 | -1) => {
    if (holdTimerRef.current !== null) {
      window.clearTimeout(holdTimerRef.current);
      holdTimerRef.current = null;
    }
    if (holdIntervalRef.current !== null) {
      window.clearInterval(holdIntervalRef.current);
      holdIntervalRef.current = null;
    }
    if (didHoldRef.current) {
      setHoldBubble(null);
      didHoldRef.current = false;
    } else {
      if (direction === 1) nextTrack();
      else prevTrack();
    }
  };

  // Double-tap left/right artwork = -10s / +10s; swipe left/right = next/prev; swipe up = queue; swipe down = close
  const handleArtPointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    swipeStartRef.current = { x: e.clientX, y: e.clientY };
  };

  const handleArtPointerUp = (e: React.PointerEvent<HTMLDivElement>) => {
    const start = swipeStartRef.current;
    swipeStartRef.current = null;
    if (!start) return;
    const dx = e.clientX - start.x;
    const dy = e.clientY - start.y;

    if (Math.abs(dx) > 54 && Math.abs(dx) > Math.abs(dy)) {
      if (dx < 0) nextTrack();
      else prevTrack();
      return;
    }
    if (dy < -60 && Math.abs(dy) > Math.abs(dx)) {
      navigate('queue');
      return;
    }
    if (dy > 70 && Math.abs(dy) > Math.abs(dx)) {
      goBack();
      return;
    }

    // Check double-tap on left or right half
    const rect = e.currentTarget.getBoundingClientRect();
    const side: 'left' | 'right' = e.clientX - rect.left < rect.width / 2 ? 'left' : 'right';
    const now = Date.now();
    if (lastTapRef.current && lastTapRef.current.side === side && now - lastTapRef.current.time < 300) {
      lastTapRef.current = null;
      const delta = side === 'left' ? -10 : 10;
      seekTo(applySeekClamp(positionSec, delta, currentTrack.durationSec));
      setTapFeedback(side === 'left' ? '« 10 s' : '10 s »');
      window.setTimeout(() => setTapFeedback(null), 650);
    } else {
      lastTapRef.current = { time: now, side };
    }
  };

  return (
    <div className="flex-1 flex flex-col min-h-0 justify-between overflow-hidden relative">
      {/* Top Bar */}
      <header className="relative z-20 px-5 pt-4 flex items-center justify-between">
        <GlassCircleButton size={42} aria-label="Collapse Now Playing" onClick={goBack}>
          <ChevronDown className="w-5 h-5" />
        </GlassCircleButton>
        {skin.player === 'cinematic' && (
          <span className="text-[11px] uppercase tracking-[0.2em] text-white/75 truncate max-w-[180px]">
            FROM · {currentTrack.album}
          </span>
        )}
        <GlassCircleButton size={42} aria-label="Open queue" onClick={() => navigate('queue')}>
          <ListMusic className="w-5 h-5" />
        </GlassCircleButton>
      </header>

      {/* Main Artwork Stage (switches cleanly across Vinyl Arc / Cinematic / Capsule) */}
      {skin.player === 'cinematic' ? (
        <div
          onPointerDown={handleArtPointerDown}
          onPointerUp={handleArtPointerUp}
          className="flex-1 flex flex-col justify-center items-center px-6 text-center"
        >
          <div className="relative w-64 h-64 rounded-[32px] overflow-hidden border border-white/25 shadow-2xl">
            <img
              src={currentTrack.artworkUrl}
              alt={currentTrack.title}
              className="w-full h-full object-cover"
            />
            {tapFeedback && (
              <div className="absolute inset-0 flex items-center justify-center bg-black/35 text-lg font-semibold text-white">
                {tapFeedback}
              </div>
            )}
          </div>
          <div className="mt-6 w-full max-w-xs">
            <input
              type="range"
              aria-label="Seek position"
              min={0}
              max={currentTrack.durationSec}
              value={positionSec}
              onChange={(e) => seekTo(Number(e.target.value))}
              className="w-full accent-[#D4FF24] cursor-pointer"
            />
            <div className="flex justify-between text-xs tabular-nums text-white/70 mt-1">
              <span style={{ color: skin.accent }}>{formatDuration(positionSec)}</span>
              <span>{formatDuration(currentTrack.durationSec)}</span>
            </div>
          </div>
        </div>
      ) : (
        /* Default Vinyl Arc (Day 09 middle screen) & Capsule */
        <div
          onPointerDown={handleArtPointerDown}
          onPointerUp={handleArtPointerUp}
          className="relative flex-1 flex flex-col items-center justify-start -mt-10 select-none"
        >
          {/* Capsule dropping from top */}
          <div
            className="relative w-[244px] h-[268px] sm:h-[296px] rounded-b-[122px] overflow-hidden border-x border-b border-white/15 shadow-2xl flex items-center justify-center"
            style={{
              background: `linear-gradient(180deg, ${rgbaFromHex(atmosphereGlow, 0.45)} 0%, rgba(3,4,7,0.85) 100%)`,
            }}
          >
            <img
              src={currentTrack.artworkUrl}
              alt=""
              aria-hidden="true"
              className="absolute inset-0 w-full h-full object-cover opacity-55 scale-110"
              style={{ filter: 'blur(18px)' }}
            />
            <div
              aria-hidden="true"
              className="absolute inset-0"
              style={{
                background: `linear-gradient(180deg, rgba(3,4,7,0.18) 0%, ${rgbaFromHex(atmosphereGlow, 0.55)} 65%, rgba(3,4,7,0.88) 100%)`,
              }}
            />
            <div className="relative z-10 px-6 text-center uppercase font-display font-bold text-[26px] leading-[1.05] tracking-[0.04em] text-white/30">
              {currentTrack.album}
            </div>
          </div>

          {/* 172px Disc + 266px ArcSeekBar centred on capsule's bottom */}
          <div className="relative -mt-[138px] flex items-center justify-center">
            <ArcSeekBar
              positionSec={positionSec}
              durationSec={currentTrack.durationSec}
              accentColor={skin.accent}
              onSeek={seekTo}
              size={266}
            />
            <div
              className="pointer-events-none absolute w-[172px] h-[172px] rounded-full p-2 border border-white/30 bg-[#030407]"
              style={{
                boxShadow: `0 0 56px ${rgbaFromHex(atmosphereGlow, 0.65)}`,
              }}
            >
              <img
                src={currentTrack.artworkUrl}
                alt={currentTrack.title}
                className="w-full h-full rounded-full object-cover"
              />
            </div>

            {tapFeedback && (
              <div className="pointer-events-none absolute px-3 py-1 rounded-full bg-black/75 border border-white/20 text-xs font-semibold text-white">
                {tapFeedback}
              </div>
            )}
          </div>

          <div className="-mt-2 text-xs tabular-nums text-white/65">
            <span className="font-semibold" style={{ color: skin.accent }}>
              {formatDuration(positionSec)}
            </span>{' '}
            / {formatDuration(currentTrack.durationSec)}
          </div>
        </div>
      )}

      {/* Title, Transport & Bottom Sheet */}
      <div className="relative z-20 px-6 pb-3 space-y-4">
        {/* Title Row */}
        <div className="flex items-center justify-between gap-3">
          <button
            type="button"
            aria-label={currentTrack.liked ? 'Unlike song' : 'Like song'}
            onClick={() => toggleLikeTrack(currentTrack.id)}
            className="w-11 h-11 rounded-full flex items-center justify-center text-white/80 hover:bg-white/10 cursor-pointer"
          >
            <Heart
              className="w-5 h-5"
              style={
                currentTrack.liked ? { fill: skin.accent, color: skin.accent } : undefined
              }
            />
          </button>
          <div className="text-center min-w-0 flex-1">
            <h2 className="font-display text-[24px] font-semibold text-white truncate">
              {currentTrack.title}
            </h2>
            <button
              type="button"
              onClick={() => navigate('artist', { artist: currentTrack.artist })}
              className="text-[13px] text-white/70 hover:text-white truncate cursor-pointer"
            >
              {currentTrack.artist}
            </button>
          </div>
          <button
            type="button"
            aria-label="Open Equaliser and Bass"
            onClick={() => navigate('equaliser')}
            className="w-11 h-11 rounded-full flex items-center justify-center text-white/80 hover:bg-white/10 cursor-pointer text-xs font-semibold"
          >
            EQ
          </button>
        </div>

        {/* Hold-to-seek live bubble */}
        {holdBubble && (
          <div className="flex justify-center">
            <div
              className="px-3.5 py-1 rounded-full text-xs font-semibold tabular-nums shadow-lg"
              style={{ backgroundColor: skin.accent, color: accentInk }}
            >
              {holdBubble}
            </div>
          </div>
        )}

        {/* Transport Controls */}
        <div className="flex items-center justify-between max-w-[330px] mx-auto">
          <button
            type="button"
            aria-label={shuffle ? 'Disable shuffle' : 'Enable shuffle'}
            onClick={toggleShuffle}
            style={
              shuffle
                ? { backgroundColor: skin.accent, color: accentInk }
                : { color: 'rgba(255,255,255,0.72)' }
            }
            className="w-11 h-11 rounded-full flex items-center justify-center transition-colors cursor-pointer"
          >
            <Shuffle className="w-[18px] h-[18px]" />
          </button>

          <button
            type="button"
            aria-label="Previous track (hold to rewind)"
            onPointerDown={() => startHoldSeek(-1)}
            onPointerUp={() => endHoldSeek(-1)}
            onPointerCancel={() => endHoldSeek(-1)}
            className="w-12 h-12 rounded-full flex items-center justify-center text-white hover:bg-white/10 cursor-pointer select-none"
          >
            <SkipBack className="w-6 h-6 fill-current" />
          </button>

          <button
            type="button"
            aria-label={isPlaying ? 'Pause (long press to stop)' : 'Play'}
            onPointerDown={() => {
              playHoldTimerRef.current = window.setTimeout(() => {
                playHoldTimerRef.current = null;
                stopPlayback();
              }, 700);
            }}
            onPointerUp={() => {
              if (playHoldTimerRef.current !== null) {
                window.clearTimeout(playHoldTimerRef.current);
                playHoldTimerRef.current = null;
                togglePlayPause();
              }
            }}
            style={{
              backgroundColor: skin.accent,
              color: accentInk,
              boxShadow: `0 0 34px ${rgbaFromHex(skin.accent, 0.45)}`,
            }}
            className="w-[68px] h-[68px] rounded-full flex items-center justify-center transition-transform duration-150 active:scale-95 cursor-pointer"
          >
            {isPlaying ? (
              <Pause className="w-7 h-7 fill-current" />
            ) : (
              <Play className="w-7 h-7 fill-current ml-0.5" />
            )}
          </button>

          <button
            type="button"
            aria-label="Next track (hold to fast-forward)"
            onPointerDown={() => startHoldSeek(1)}
            onPointerUp={() => endHoldSeek(1)}
            onPointerCancel={() => endHoldSeek(1)}
            className="w-12 h-12 rounded-full flex items-center justify-center text-white hover:bg-white/10 cursor-pointer select-none"
          >
            <SkipForward className="w-6 h-6 fill-current" />
          </button>

          <button
            type="button"
            aria-label={`Repeat mode: ${repeatMode}`}
            onClick={cycleRepeat}
            style={
              repeatMode !== 'off'
                ? { backgroundColor: skin.accent, color: accentInk }
                : { color: 'rgba(255,255,255,0.72)' }
            }
            className="w-11 h-11 rounded-full flex items-center justify-center transition-colors cursor-pointer"
          >
            {repeatMode === 'one' ? (
              <Repeat1 className="w-[18px] h-[18px]" />
            ) : (
              <Repeat className="w-[18px] h-[18px]" />
            )}
          </button>
        </div>

        {/* Volume + Hint */}
        <div className="flex items-center gap-2.5 max-w-[290px] mx-auto">
          <button
            type="button"
            aria-label={muted ? 'Unmute' : 'Mute'}
            onClick={toggleMute}
            className="w-8 h-8 rounded-full flex items-center justify-center text-white/65 hover:text-white cursor-pointer"
          >
            {muted || volume === 0 ? (
              <VolumeX className="w-4 h-4" />
            ) : (
              <Volume2 className="w-4 h-4" />
            )}
          </button>
          <input
            type="range"
            aria-label="Volume"
            min={0}
            max={100}
            value={muted ? 0 : volume}
            onChange={(e) => setVolumePercent(Number(e.target.value))}
            className="flex-1 h-1 accent-[#D4FF24] cursor-pointer"
          />
          <span className="text-[11px] tabular-nums text-white/55 w-8 text-right">
            {muted ? '0%' : `${volume}%`}
          </span>
        </div>

        <div className="text-center text-[11px] text-white/50">
          Hold ⏮ or ⏭ to rewind or fast-forward · {progressPct.toFixed(0)}%
        </div>
      </div>

      {/* Bottom Frosted Cobalt Sheet: Lyrics & Up Next · 3 */}
      <div
        className="mx-1 rounded-t-[32px] px-5 pt-3.5 pb-5 border-t border-white/15 flex items-center justify-center gap-3"
        style={{
          backgroundColor: rgbaFromHex(atmosphereGlow, 0.22),
          backdropFilter: 'blur(22px)',
          WebkitBackdropFilter: 'blur(22px)',
        }}
      >
        <button
          type="button"
          onClick={() => navigate('lyrics')}
          className="h-11 px-6 rounded-full bg-white/10 border border-white/28 text-sm font-medium text-white cursor-pointer hover:bg-white/18 transition-colors"
        >
          Lyrics
        </button>
        <button
          type="button"
          onClick={() => navigate('queue')}
          style={{ backgroundColor: skin.accent, color: accentInk }}
          className="h-11 px-6 rounded-full text-sm font-semibold cursor-pointer transition-transform active:scale-95"
        >
          Up next · {Math.min(3, upNextTracks.length)}
        </button>
      </div>
    </div>
  );
};
