import React, { useEffect, useState } from 'react';
import {
  ChevronUp,
  Heart,
  Lock,
  Pause,
  Play,
  SkipBack,
  SkipForward,
  Unlock,
} from 'lucide-react';
import { GlassCircleButton } from '../components/GlassUI';
import { LulamaMark } from '../components/LulamaLogo';
import { EmptyLibraryStage } from '../components/PhoneMusicPicker';
import { pickContrastingText, rgbaFromHex } from '../core/atmosphere';
import { formatClock, formatDuration } from '../core/durationFormat';
import { useLulama } from '../state/LulamaContext';

export const LockModeScreen: React.FC = () => {
  const {
    currentTrack,
    isPlaying,
    positionSec,
    togglePlayPause,
    nextTrack,
    prevTrack,
    toggleLikeTrack,
    sleepTimer,
    goBack,
    skin,
  } = useLulama();

  const [now, setNow] = useState(() => new Date());
  const [tileLocked, setTileLocked] = useState(false);

  useEffect(() => {
    const id = window.setInterval(() => setNow(new Date()), 10000);
    return () => window.clearInterval(id);
  }, []);

  if (!currentTrack) {
    return (
      <EmptyLibraryStage
        title="Lock Mode needs a song"
        subtitle="Load music from your phone first to use the lock-screen player."
      />
    );
  }

  const { time, dateLabel } = formatClock(now);
  const accentInk = pickContrastingText(skin.accent);
  const progress = Math.max(
    0,
    Math.min(100, (positionSec / Math.max(1, currentTrack.durationSec)) * 100),
  );
  const remainingSec = Math.max(0, currentTrack.durationSec - positionSec);

  return (
    <div className="relative flex-1 flex flex-col items-center justify-between px-5 pt-10 pb-8 overflow-hidden select-none">
      {/* Blurred full-bleed art */}
      <img
        src={currentTrack.artworkUrl}
        alt=""
        aria-hidden="true"
        className="absolute inset-0 w-full h-full object-cover opacity-35 scale-110"
        style={{ filter: 'blur(30px)' }}
      />
      <div
        aria-hidden="true"
        className="absolute inset-0 bg-gradient-to-b from-black/60 via-black/75 to-black/95"
      />

      {/* Giant Clock */}
      <div className="relative z-10 text-center">
        <Lock className="w-4 h-4 text-white/70 mx-auto mb-2" />
        <div className="text-xs text-white/75">{dateLabel}</div>
        <div className="font-display text-[88px] leading-none font-light tracking-[-0.05em] text-white tabular-nums mt-1">
          {time}
        </div>
      </div>

      {/* 360px Widget Tile */}
      <div className="relative z-10 w-full max-w-[348px] aspect-square rounded-[36px] overflow-hidden border border-white/25 shadow-2xl flex flex-col justify-between p-4">
        <img
          src={currentTrack.artworkUrl}
          alt={currentTrack.title}
          className="absolute inset-0 w-full h-full object-cover"
        />
        <div
          aria-hidden="true"
          className="absolute inset-0 bg-gradient-to-b from-black/60 via-transparent to-black/85"
        />

        {/* Tile Top: Logo + Title + Like */}
        <div className="relative z-10 flex items-center justify-between gap-2.5">
          <div className="flex items-center gap-2.5 min-w-0">
            <div className="w-9 h-9 rounded-xl bg-black/75 border border-white/20 flex items-center justify-center shrink-0">
              <LulamaMark size={16} accentColor={skin.accent} />
            </div>
            <div className="min-w-0">
              <div className="text-sm font-semibold text-white truncate">
                {currentTrack.title}
              </div>
              <div className="text-xs text-white/75 truncate">{currentTrack.artist}</div>
            </div>
          </div>
          <button
            type="button"
            disabled={tileLocked}
            aria-label={currentTrack.liked ? 'Unlike' : 'Like'}
            onClick={() => toggleLikeTrack(currentTrack.id)}
            className="w-10 h-10 rounded-full bg-white/15 border border-white/25 backdrop-blur-md flex items-center justify-center text-white cursor-pointer disabled:opacity-40"
          >
            <Heart
              className="w-4 h-4"
              style={
                currentTrack.liked ? { fill: skin.accent, color: skin.accent } : undefined
              }
            />
          </button>
        </div>

        {/* Tile Bottom: Progress + Controls */}
        <div className="relative z-10 space-y-3">
          <div>
            <div className="h-1.5 rounded-full bg-white/25 overflow-hidden">
              <div
                className="h-full rounded-full"
                style={{ width: `${progress}%`, backgroundColor: skin.accent }}
              />
            </div>
            <div className="mt-1 flex justify-between text-[11px] tabular-nums text-white/75">
              <span>{formatDuration(positionSec)}</span>
              <span>−{formatDuration(remainingSec)}</span>
            </div>
          </div>

          <div className="flex items-center justify-center gap-5">
            <GlassCircleButton
              size={52}
              disabled={tileLocked}
              aria-label="Previous song"
              onClick={prevTrack}
            >
              <SkipBack className="w-5 h-5 fill-current" />
            </GlassCircleButton>
            <button
              type="button"
              disabled={tileLocked}
              aria-label={isPlaying ? 'Pause' : 'Play'}
              onClick={togglePlayPause}
              style={{ backgroundColor: skin.accent, color: accentInk }}
              className="w-16 h-16 rounded-full flex items-center justify-center shadow-xl cursor-pointer disabled:opacity-40 transition-transform active:scale-95"
            >
              {isPlaying ? (
                <Pause className="w-6 h-6 fill-current" />
              ) : (
                <Play className="w-6 h-6 fill-current ml-0.5" />
              )}
            </button>
            <GlassCircleButton
              size={52}
              disabled={tileLocked}
              aria-label="Next song"
              onClick={nextTrack}
            >
              <SkipForward className="w-5 h-5 fill-current" />
            </GlassCircleButton>
          </div>
        </div>
      </div>

      {/* Status Chips & Unlock */}
      <div className="relative z-10 flex flex-col items-center gap-4">
        <div className="flex items-center gap-2">
          {sleepTimer.active && (
            <span className="px-3.5 py-1.5 rounded-full bg-white/10 border border-white/20 text-xs text-white/80">
              Sleep in {Math.ceil(sleepTimer.remainingSec / 60)} min
            </span>
          )}
          <button
            type="button"
            onClick={() => setTileLocked((v) => !v)}
            className="px-3.5 py-1.5 rounded-full bg-white/10 border border-white/20 text-xs text-white/80 inline-flex items-center gap-1.5 cursor-pointer"
          >
            {tileLocked ? <Lock className="w-3 h-3" /> : <Unlock className="w-3 h-3" />}
            {tileLocked ? 'Tile locked' : 'Touch locked'}
          </button>
        </div>

        <button
          type="button"
          onClick={goBack}
          className="flex flex-col items-center gap-1 text-white/75 hover:text-white cursor-pointer"
        >
          <ChevronUp className="w-4 h-4" />
          <span className="text-[11px] uppercase tracking-[0.2em]">
            SWIPE UP TO UNLOCK
          </span>
        </button>
      </div>
    </div>
  );
};

export const LandscapeClockScreen: React.FC = () => {
  const {
    currentTrack,
    upNextTracks,
    isPlaying,
    positionSec,
    togglePlayPause,
    nextTrack,
    prevTrack,
    seekTo,
    goBack,
    skin,
    atmosphereGlow,
    sleepTimer,
  } = useLulama();

  const [now, setNow] = useState(() => new Date());

  useEffect(() => {
    const id = window.setInterval(() => setNow(new Date()), 10000);
    return () => window.clearInterval(id);
  }, []);

  if (!currentTrack) {
    return (
      <EmptyLibraryStage
        title="Landscape Clock needs a song"
        subtitle="Load music from your phone first to display track info beside the clock."
      />
    );
  }

  const { time, dateDotLabel } = formatClock(now);
  const progress = Math.max(
    0,
    Math.min(100, (positionSec / Math.max(1, currentTrack.durationSec)) * 100),
  );
  const nextThree = upNextTracks.slice(0, 3);

  return (
    <div className="relative flex-1 grid grid-cols-1 md:grid-cols-2 min-h-0 bg-[#030407] overflow-hidden">
      {/* Left: Blurred Art + Cobalt Gradient + Glass Progress + 64px Glass Controls */}
      <div className="relative flex flex-col justify-between p-6 overflow-hidden">
        <img
          src={currentTrack.artworkUrl}
          alt={currentTrack.title}
          className="absolute inset-0 w-full h-full object-cover opacity-55"
        />
        <div
          aria-hidden="true"
          className="absolute inset-0"
          style={{
            background: `linear-gradient(135deg, ${rgbaFromHex(atmosphereGlow, 0.45)} 0%, rgba(3,4,7,0.88) 100%)`,
          }}
        />

        <div className="relative z-10 flex items-center justify-between">
          <span className="px-3.5 py-1 rounded-full bg-white/12 border border-white/25 text-xs text-white backdrop-blur-md">
            Playing
          </span>
          <button
            type="button"
            onClick={goBack}
            className="h-9 px-3.5 rounded-full bg-white/12 border border-white/25 text-xs text-white backdrop-blur-md cursor-pointer"
          >
            Exit clock
          </button>
        </div>

        <div className="relative z-10 space-y-5 my-auto pt-8">
          <div>
            <h1 className="font-display text-[36px] leading-[1.04] font-bold text-white truncate">
              {currentTrack.title}
            </h1>
            <p className="mt-1 text-sm text-white/75 truncate">{currentTrack.artist}</p>
          </div>

          {/* Glass Progress Bar with Lime Edge */}
          <div
            onClick={(e) => {
              const rect = e.currentTarget.getBoundingClientRect();
              const ratio = (e.clientX - rect.left) / rect.width;
              seekTo(Math.round(ratio * currentTrack.durationSec));
            }}
            className="relative h-8 rounded-full bg-white/12 border border-white/25 backdrop-blur-md overflow-hidden flex items-center justify-between px-3.5 cursor-pointer"
          >
            <div
              className="absolute inset-y-0 left-0 bg-white/22"
              style={{ width: `${progress}%`, borderRight: `3px solid ${skin.accent}` }}
            />
            <span className="relative z-10 text-xs tabular-nums text-white">
              {formatDuration(positionSec)}
            </span>
            <span className="relative z-10 text-xs tabular-nums text-white/80">
              {formatDuration(currentTrack.durationSec)}
            </span>
          </div>

          {/* 3 x 64px Glass Controls */}
          <div className="flex items-center gap-4">
            <GlassCircleButton size={62} aria-label="Previous" onClick={prevTrack}>
              <SkipBack className="w-5 h-5" />
            </GlassCircleButton>
            <GlassCircleButton
              size={62}
              aria-label={isPlaying ? 'Pause' : 'Play'}
              onClick={togglePlayPause}
            >
              {isPlaying ? <Pause className="w-5 h-5" /> : <Play className="w-5 h-5 ml-0.5" />}
            </GlassCircleButton>
            <GlassCircleButton size={62} aria-label="Next" onClick={nextTrack}>
              <SkipForward className="w-5 h-5" />
            </GlassCircleButton>
          </div>
        </div>
      </div>

      {/* Right: Giant 112px Clock + Date + Up Next 3 */}
      <div className="flex flex-col justify-between p-8 md:p-12 bg-[#030407] border-t md:border-t-0 md:border-l border-white/10 text-right">
        <div className="my-auto">
          <div className="font-display text-[84px] md:text-[124px] leading-none font-extralight tracking-[-0.05em] text-white tabular-nums">
            {time}
          </div>
          <div className="mt-3 text-base text-white/65">{dateDotLabel}</div>
          {sleepTimer.active && (
            <div className="mt-2 text-sm" style={{ color: skin.accent }}>
              Sleep in {Math.ceil(sleepTimer.remainingSec / 60)} min
            </div>
          )}
        </div>

        <div className="mt-6 pt-6 border-t border-white/10">
          <div className="text-[11px] uppercase tracking-[0.16em] text-white/50 mb-3">
            UP NEXT
          </div>
          <div className="flex items-center justify-end gap-3">
            {nextThree.map((t) => (
              <img
                key={t.id}
                src={t.artworkUrl}
                alt={t.title}
                className="w-16 h-16 rounded-2xl object-cover border border-white/20"
              />
            ))}
          </div>
          {nextThree.length > 0 && (
            <div className="mt-2.5 text-xs text-white/65 truncate">
              {nextThree.map((t) => t.title).join(' · ')}
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
