import React, { useMemo, useState } from 'react';
import {
  ChevronUp,
  Edit3,
  ListMusic,
  Pause,
  Play,
  Repeat,
  Repeat1,
  Share2,
  SkipBack,
  SkipForward,
  Timer,
} from 'lucide-react';
import { GlassCircleButton, LimePillButton } from '../components/GlassUI';
import { EmptyLibraryStage } from '../components/PhoneMusicPicker';
import { rgbaFromHex } from '../core/atmosphere';
import { formatDuration } from '../core/durationFormat';
import { getActiveLyricIndex, parseLrc, serializeLrc } from '../core/lrcParser';
import { useLulama } from '../state/LulamaContext';
import type { LyricLine } from '../types/lulama';

export const LyricsScreen: React.FC = () => {
  const {
    currentTrack,
    isPlaying,
    positionSec,
    togglePlayPause,
    nextTrack,
    prevTrack,
    seekTo,
    repeatMode,
    cycleRepeat,
    updateTrackLyrics,
    navigate,
    goBack,
    skin,
    atmosphereGlow,
    showToast,
  } = useLulama();

  const [editing, setEditing] = useState(false);
  const [draftText, setDraftText] = useState('');
  const [syncLines, setSyncLines] = useState<LyricLine[]>([]);

  const lyrics = currentTrack?.lyrics ?? [];
  const activeIdx = useMemo(
    () => getActiveLyricIndex(lyrics, positionSec),
    [lyrics, positionSec],
  );

  if (!currentTrack) {
    return (
      <EmptyLibraryStage
        title="No lyrics to show"
        subtitle="Add music from your phone (including .lrc files) to view synced lyrics."
      />
    );
  }

  const progress = Math.max(
    0,
    Math.min(1, positionSec / Math.max(1, currentTrack.durationSec)),
  );

  const openEditor = () => {
    const existing =
      lyrics.length > 0
        ? serializeLrc(lyrics)
        : '[00:00.00] Write or paste lines here\n[00:10.00] Then tap Stamp to sync';
    setDraftText(existing);
    setSyncLines(lyrics);
    setEditing(true);
  };

  const handleSaveEditor = () => {
    const parsed = parseLrc(draftText);
    if (parsed.length > 0) {
      updateTrackLyrics(currentTrack.id, parsed, `${currentTrack.title}.lrc`);
    } else {
      const plain = draftText
        .split(/\r?\n/)
        .map((l) => l.trim())
        .filter(Boolean)
        .map((text, idx) => ({ timeSec: idx * 8, text }));
      updateTrackLyrics(currentTrack.id, plain, `${currentTrack.title}.lrc`);
    }
    setEditing(false);
  };

  const handleStampNextLine = () => {
    const rawLines = draftText
      .split(/\r?\n/)
      .map((l) => l.replace(/^\[\d{1,2}:\d{2}(?:\.\d{1,3})?\]\s*/, '').trim())
      .filter(Boolean);
    const nextIdx = syncLines.length;
    if (nextIdx >= rawLines.length) return;
    const updated = [
      ...syncLines,
      { timeSec: Number(positionSec.toFixed(2)), text: rawLines[nextIdx] },
    ];
    setSyncLines(updated);
    const rebuilt = rawLines
      .map((text, i) => {
        const stamped = updated[i];
        if (!stamped) return text;
        return serializeLrc([stamped]);
      })
      .join('\n');
    setDraftText(rebuilt);
  };

  const handleShareLyrics = async () => {
    const body = lyrics.map((l) => l.text).join('\n') || currentTrack.title;
    if (navigator.clipboard) {
      await navigator.clipboard.writeText(
        `${currentTrack.title} — ${currentTrack.artist}\n\n${body}`,
      );
      showToast('Lyrics copied');
    }
  };

  return (
    <div className="flex-1 flex flex-col min-h-0 justify-between overflow-hidden relative">
      {/* Top Bar */}
      <header className="px-5 pt-4 flex items-center justify-between">
        <GlassCircleButton size={42} aria-label="Back from Lyrics" onClick={goBack}>
          <ChevronUp className="w-5 h-5" />
        </GlassCircleButton>
        <span className="text-base font-medium text-[#FFF9F6]">
          Live <span className="font-editorial text-xl text-[#FFBE98]">Lyrics</span>
        </span>
        <div className="flex items-center gap-2">
          <GlassCircleButton size={42} aria-label="Edit or sync lyrics" onClick={openEditor}>
            <Edit3 className="w-4 h-4" />
          </GlassCircleButton>
          <GlassCircleButton size={42} aria-label="Open queue" onClick={() => navigate('queue')}>
            <ListMusic className="w-4 h-4" />
          </GlassCircleButton>
        </div>
      </header>

      {/* Main Split: Half Disc on Left Edge + Scrolling Synced Lines on Right */}
      {editing ? (
        <div className="flex-1 px-5 py-4 flex flex-col gap-3 min-h-0">
          <div className="flex items-center justify-between gap-2">
            <span className="text-xs text-[#E5D9F2]/75">
              Tap Stamp while song plays to sync timestamps (.lrc)
            </span>
            <button
              type="button"
              onClick={handleStampNextLine}
              style={{ backgroundColor: '#FFF8F4', color: '#140B1C' }}
              className="h-9 px-3.5 rounded-full text-xs font-semibold inline-flex items-center gap-1.5 cursor-pointer shrink-0"
            >
              <Timer className="w-3.5 h-3.5" /> Stamp {formatDuration(positionSec)}
            </button>
          </div>
          <textarea
            value={draftText}
            onChange={(e) => setDraftText(e.target.value)}
            aria-label="Lyrics LRC editor"
            className="flex-1 w-full rounded-[24px] bg-[#160B21]/75 border border-[#FFE5D6]/22 p-4 text-sm text-[#FFF9F6] font-mono resize-none focus:outline-none focus:border-[#FFBE98]"
          />
          <div className="flex justify-end gap-2">
            <LimePillButton variant="glass" onClick={() => setEditing(false)}>
              Cancel
            </LimePillButton>
            <LimePillButton variant="cream" onClick={handleSaveEditor}>
              Save .lrc
            </LimePillButton>
          </div>
        </div>
      ) : (
        <div className="flex-1 relative flex items-center min-h-0 overflow-hidden my-2">
          {/* Left Half Disc + Gradient Progress Ring */}
          <div className="relative -ml-[112px] w-[236px] h-[236px] shrink-0 flex items-center justify-center">
            <svg className="w-[236px] h-[236px] -rotate-90" viewBox="0 0 236 236">
              <circle
                cx="118"
                cy="118"
                r="108"
                fill="none"
                stroke="rgba(255,229,214,0.18)"
                strokeWidth="3"
              />
              <circle
                cx="118"
                cy="118"
                r="108"
                fill="none"
                stroke={skin.accent}
                strokeWidth="3.5"
                strokeLinecap="round"
                strokeDasharray={2 * Math.PI * 108}
                strokeDashoffset={2 * Math.PI * 108 * (1 - progress)}
              />
            </svg>
            <div
              className="absolute w-[196px] h-[196px] rounded-full p-2 bg-[#120A19] border border-[#FFE5D6]/25"
              style={{
                boxShadow: `0 0 48px ${rgbaFromHex(skin.accent, 0.35)}, 0 0 60px ${rgbaFromHex(atmosphereGlow, 0.4)}`,
              }}
            >
              <img
                src={currentTrack.artworkUrl}
                alt={currentTrack.title}
                className="w-full h-full rounded-full object-cover"
              />
            </div>
          </div>

          {/* Right Lyrics Lines */}
          <div className="flex-1 h-full overflow-y-auto px-5 py-6 flex flex-col justify-center gap-4">
            {lyrics.length === 0 ? (
              <div className="space-y-3">
                <p className="text-base text-[#FFF9F6]/75">
                  No local .lrc lyrics found for this track.
                </p>
                <p className="text-xs text-[#E5D9F2]/55">
                  LULAMA never invents or downloads lyrics. Add your own or import a .lrc file.
                </p>
                <LimePillButton variant="cream" onClick={openEditor}>
                  Add &amp; sync lyrics
                </LimePillButton>
              </div>
            ) : (
              lyrics.map((line, idx) => {
                const isActive = idx === activeIdx;
                return (
                  <button
                    key={`${line.timeSec}-${idx}`}
                    type="button"
                    onClick={() => seekTo(line.timeSec)}
                    className={`text-left transition-all duration-200 cursor-pointer ${
                      isActive
                        ? 'font-display text-[25px] leading-[1.15] font-bold text-[#FFBE98]'
                        : 'text-[16px] leading-[1.35] font-normal text-[#E5D9F2]/40 hover:text-[#FFF9F6]/80'
                    }`}
                  >
                    {line.text}
                  </button>
                );
              })
            )}
          </div>
        </div>
      )}

      {/* Synced Source Chip + Bottom Controls */}
      <div className="px-5 pb-5 space-y-4">
        {lyrics.length > 0 && (
          <div className="flex justify-center">
            <div className="px-4 py-1.5 rounded-full bg-white/8 border border-[#FFE5D6]/18 text-[11px] text-[#E5D9F2]/75 truncate max-w-full">
              Synced from {currentTrack.lrcSource ?? `${currentTrack.title}.lrc`} · Tap a line to jump there
            </div>
          </div>
        )}

        <div className="text-center">
          <div className="text-xs tabular-nums text-[#E5D9F2]/65">
            {formatDuration(positionSec)}
          </div>
          <div className="text-base font-semibold text-[#FFF9F6] truncate">
            {currentTrack.title}
          </div>
        </div>

        <div className="flex items-center justify-between max-w-[300px] mx-auto">
          <button
            type="button"
            aria-label="Toggle repeat"
            onClick={cycleRepeat}
            className="w-11 h-11 rounded-full flex items-center justify-center text-[#E5D9F2]/75 hover:bg-white/10 cursor-pointer"
          >
            {repeatMode === 'one' ? (
              <Repeat1 className="w-5 h-5" />
            ) : (
              <Repeat className="w-5 h-5" />
            )}
          </button>
          <button
            type="button"
            aria-label="Previous song"
            onClick={prevTrack}
            className="w-11 h-11 rounded-full flex items-center justify-center text-[#FFF9F6] hover:bg-white/10 cursor-pointer"
          >
            <SkipBack className="w-5 h-5 fill-current" />
          </button>
          <button
            type="button"
            aria-label={isPlaying ? 'Pause' : 'Play'}
            onClick={togglePlayPause}
            style={{
              backgroundColor: '#FFF8F4',
              color: '#140B1C',
              boxShadow: `0 6px 24px ${rgbaFromHex(skin.accent, 0.35)}`,
            }}
            className="w-16 h-16 rounded-full flex items-center justify-center cursor-pointer transition-transform active:scale-95"
          >
            {isPlaying ? (
              <Pause className="w-6 h-6 fill-current" />
            ) : (
              <Play className="w-6 h-6 fill-current ml-0.5" />
            )}
          </button>
          <button
            type="button"
            aria-label="Next song"
            onClick={nextTrack}
            className="w-11 h-11 rounded-full flex items-center justify-center text-[#FFF9F6] hover:bg-white/10 cursor-pointer"
          >
            <SkipForward className="w-5 h-5 fill-current" />
          </button>
          <button
            type="button"
            aria-label="Share lyrics"
            onClick={handleShareLyrics}
            className="w-11 h-11 rounded-full flex items-center justify-center text-[#E5D9F2]/75 hover:bg-white/10 cursor-pointer"
          >
            <Share2 className="w-5 h-5" />
          </button>
        </div>
      </div>
    </div>
  );
};
