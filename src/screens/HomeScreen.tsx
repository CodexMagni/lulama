import React, { useEffect, useMemo, useState } from 'react';
import {
  Bell,
  FileText,
  Heart,
  ListMusic,
  Lock,
  Mic,
  Moon,
  Palette,
  Pause,
  Play,
  RefreshCw,
  Search,
  Sliders,
  SlidersHorizontal,
} from 'lucide-react';
import {
  FilterPill,
  FloatingHotspotNode,
  GlassCircleButton,
} from '../components/GlassUI';
import { LulamaMark } from '../components/LulamaLogo';
import { PhoneMusicPickerButtons } from '../components/PhoneMusicPicker';
import { rgbaFromHex } from '../core/atmosphere';
import { DEFAULT_PERSON_ART } from '../core/brand';
import { formatDuration, formatTrackIndex } from '../core/durationFormat';
import { spacedWordmark } from '../core/identity';
import { useLulama } from '../state/LulamaContext';

type HomeRailTab = 'unplayed' | 'recent' | 'top' | 'liked' | 'hires';

export const HomeScreen: React.FC = () => {
  const {
    identity,
    tracks,
    isHydrating,
    currentTrack,
    isPlaying,
    playTrack,
    togglePlayPause,
    toggleLikeTrack,
    navigate,
    discovery,
    discoveryCountdownSec,
    skipDiscoveryPick,
    activeQuote,
    refreshQuote,
    bassDb,
    sleepTimer,
    skin,
  } = useLulama();

  const [railTab, setRailTab] = useState<HomeRailTab>('unplayed');
  const [typedQuote, setTypedQuote] = useState<string>(activeQuote.text);
  const [activeCardIdx, setActiveCardIdx] = useState<number>(0);

  // Type-in quote animation over 400ms
  useEffect(() => {
    const full = activeQuote.text;
    let i = 0;
    setTypedQuote('');
    const stepMs = Math.max(8, Math.floor(400 / Math.max(1, full.length)));
    const timer = window.setInterval(() => {
      i += 2;
      if (i >= full.length) {
        setTypedQuote(full);
        window.clearInterval(timer);
      } else {
        setTypedQuote(full.slice(0, i));
      }
    }, stepMs);
    return () => window.clearInterval(timer);
  }, [activeQuote.text]);

  const cardTracks = useMemo(() => {
    if (tracks.length === 0) return [];
    if (railTab === 'unplayed') {
      const unplayed = tracks.filter((t) => t.playCount === 0);
      if (discovery.track) {
        const rest = unplayed.filter((t) => t.id !== discovery.track!.id);
        return [discovery.track, ...rest];
      }
      return unplayed.length > 0 ? unplayed : tracks.slice(0, 6);
    }
    if (railTab === 'recent') {
      return [...tracks]
        .sort((a, b) => (b.lastPlayedAt ?? b.addedAt) - (a.lastPlayedAt ?? a.addedAt))
        .slice(0, 6);
    }
    if (railTab === 'liked') {
      const liked = tracks.filter((t) => t.liked);
      return liked.length > 0 ? liked : tracks.slice(0, 6);
    }
    if (railTab === 'hires') {
      const hires = tracks.filter((t) => t.format === 'FLAC' || t.format === 'WAV');
      return hires.length > 0 ? hires : tracks.slice(0, 6);
    }
    return [...tracks].sort((a, b) => b.playCount - a.playCount).slice(0, 6);
  }, [railTab, tracks, discovery.track]);

  useEffect(() => {
    setActiveCardIdx(0);
  }, [railTab]);

  const activeCardTrack =
    cardTracks.length > 0 ? cardTracks[activeCardIdx % cardTracks.length] : undefined;
  const peekCardTrack =
    cardTracks.length > 1 ? cardTracks[(activeCardIdx + 1) % cardTracks.length] : undefined;

  const albumTracks = useMemo(() => {
    if (!activeCardTrack) return [];
    return tracks
      .filter((t) => t.album === activeCardTrack.album)
      .sort((a, b) => a.trackNumber - b.trackNumber);
  }, [tracks, activeCardTrack]);

  const captionLabel =
    tracks.length === 0
      ? 'Your phone library'
      : railTab === 'unplayed'
        ? discovery.label
        : railTab === 'recent'
          ? 'Recently played'
          : railTab === 'liked'
            ? 'Favourites'
            : railTab === 'hires'
              ? 'Lossless Hi-Res'
              : 'Most played';

  const displayGreetingName = identity.greetingName.trim() || 'there';

  return (
    <div className="flex-1 flex flex-col min-h-0 overflow-y-auto pb-4">
      {/* Top Header (Image 1 Style: Left Studio Orb + Brand, Right Queue/Bell + Avatar Orb) */}
      <header className="px-5 pt-3 pb-2.5 flex items-center justify-between gap-2">
        <div className="flex items-center gap-2.5 min-w-0">
          <GlassCircleButton
            size={40}
            aria-label="Open Design Studio"
            onClick={() => navigate('designStudio')}
          >
            <Palette className="w-[17px] h-[17px]" />
          </GlassCircleButton>
          <div className="flex items-center gap-2 min-w-0">
            <LulamaMark size={18} accentColor={skin.accent} />
            <span className="text-[12px] font-normal text-[#FFF9F6]/90 tracking-[0.32em] truncate">
              {spacedWordmark(identity.appName)}
            </span>
          </div>
        </div>

        <div className="flex items-center gap-2 shrink-0">
          <GlassCircleButton
            size={40}
            aria-label="Open queue"
            onClick={() => navigate('queue')}
          >
            <Bell className="w-[17px] h-[17px]" />
          </GlassCircleButton>
          <button
            type="button"
            aria-label="Open Identity Studio"
            onClick={() => navigate('identityStudio')}
            className="w-10 h-10 rounded-full p-[1.5px] shrink-0 cursor-pointer transition-transform active:scale-95"
            style={{
              background: `linear-gradient(135deg, ${skin.accent}, ${skin.glow})`,
            }}
          >
            <img
              src={identity.pageImageUrl || DEFAULT_PERSON_ART}
              alt={displayGreetingName}
              className="w-full h-full rounded-full object-cover"
            />
          </button>
        </div>
      </header>

      {/* Editorial Greeting + Quote */}
      <section className="px-5 pt-1 pb-3">
        <h1 className="font-display text-[34px] leading-[1.06] tracking-[-0.02em] text-[#FFF9F6]">
          <span className="font-medium">Hi, </span>
          <span className="font-editorial text-[40px] text-[#FFBE98]">
            {displayGreetingName}
          </span>
        </h1>
        <button
          type="button"
          onClick={refreshQuote}
          title="Tap for another motivating line"
          className="mt-1 text-left text-[12.5px] text-[#E5D9F2]/75 hover:text-[#FFF9F6] transition-colors cursor-pointer"
        >
          {typedQuote}
        </button>
      </section>

      {/* Search Pill + Filter/EQ Orb Row (Image 1 Right Screen) */}
      <section className="px-5 pb-3 flex items-center gap-2.5">
        <button
          type="button"
          onClick={() => navigate('search')}
          className="flex-1 h-11 rounded-full px-4 flex items-center gap-2.5 text-left cursor-pointer transition-colors hover:bg-white/12"
          style={{
            backgroundColor: 'rgba(255, 244, 238, 0.08)',
            border: '1px solid rgba(255, 229, 214, 0.16)',
            backdropFilter: 'blur(18px)',
          }}
        >
          <Search className="w-4 h-4 text-[#E5D9F2]/65 shrink-0" />
          <span className="text-xs text-[#E5D9F2]/55 flex-1 truncate">
            Search songs, artists, albums...
          </span>
          <Mic
            className="w-4 h-4 shrink-0"
            style={{ color: skin.accent }}
          />
        </button>
        <GlassCircleButton
          size={44}
          aria-label="Open Sound and Equaliser"
          onClick={() => navigate('equaliser')}
        >
          <SlidersHorizontal className="w-[17px] h-[17px]" />
        </GlassCircleButton>
      </section>

      {/* Horizontal Filter Pills (Image 1 Solid Cream Active Pill + Smoked Glass Inactive Pills) */}
      <section
        role="tablist"
        aria-label="Home discovery sections"
        className="px-5 pb-3 flex items-center gap-2 overflow-x-auto no-scrollbar"
      >
        {(
          [
            { id: 'unplayed', label: 'Unplayed' },
            { id: 'recent', label: 'Recent' },
            { id: 'top', label: 'Top' },
            { id: 'liked', label: 'Liked' },
            { id: 'hires', label: 'Hi-Res' },
          ] as const
        ).map((t) => (
          <FilterPill
            key={t.id}
            role="tab"
            aria-selected={railTab === t.id}
            active={railTab === t.id}
            onClick={() => setRailTab(t.id)}
          >
            {t.label}
          </FilterPill>
        ))}
      </section>

      {/* Spatial Discovery Stage with Floating Interactive Hotspot Nodes */}
      <section className="px-5">
        <div className="flex items-center justify-between gap-2 mb-2.5">
          <button
            type="button"
            onClick={
              tracks.length > 0 && railTab === 'unplayed' ? skipDiscoveryPick : undefined
            }
            className="h-7 px-3 rounded-full bg-white/8 border border-[#FFE5D6]/18 text-[11px] font-medium text-[#FFF9F6]/90 backdrop-blur-md inline-flex items-center gap-1.5 cursor-pointer truncate max-w-[220px]"
          >
            <span className="truncate">{captionLabel}</span>
            {tracks.length > 0 && railTab === 'unplayed' && (
              <RefreshCw className="w-3 h-3 shrink-0 opacity-75" />
            )}
          </button>
          {tracks.length > 0 && railTab === 'unplayed' && (
            <span className="text-[11px] text-[#E5D9F2]/60 tabular-nums whitespace-nowrap">
              Next pick {formatDuration(discoveryCountdownSec)}
            </span>
          )}
        </div>

        {activeCardTrack ? (
          <div className="flex items-stretch gap-3 overflow-hidden">
            {/* Hero Spatial Card with Floating Hotspot Nodes */}
            <div
              style={{
                background:
                  skin.homeCard === 'artFilledFrame'
                    ? `linear-gradient(145deg, ${rgbaFromHex(skin.accent, 0.34)} 0%, ${rgbaFromHex(activeCardTrack.palette.vibrant, 0.42)} 50%, rgba(22,11,33,0.9) 100%)`
                    : 'rgba(255, 244, 238, 0.1)',
                border: '1px solid rgba(255, 229, 214, 0.24)',
              }}
              className="relative flex-1 min-w-[238px] h-[272px] rounded-[30px] p-2.5 shadow-2xl"
            >
              <div className="relative w-full h-full rounded-[22px] overflow-hidden bg-[#120A19]">
                <img
                  src={activeCardTrack.artworkUrl}
                  alt={activeCardTrack.title}
                  className="w-full h-full object-cover"
                />
                {/* Dual-aura Violet + Peach soft atmospheric overlay */}
                <div
                  aria-hidden="true"
                  className="absolute inset-0"
                  style={{
                    background: `linear-gradient(180deg, ${rgbaFromHex(skin.glow, 0.18)} 0%, rgba(18,10,25,0.22) 45%, rgba(18,10,25,0.92) 100%)`,
                  }}
                />

                {/* Floating Interactive Hotspot Nodes (Inspired by Image 1 room pins) */}
                <div className="absolute top-3 inset-x-3 flex items-center justify-between">
                  <FloatingHotspotNode
                    label="Open Equaliser"
                    onClick={() => navigate('equaliser')}
                  >
                    <Sliders className="w-4 h-4" />
                  </FloatingHotspotNode>

                  <div className="flex items-center gap-2">
                    <FloatingHotspotNode
                      label="Open Lyrics"
                      onClick={() => navigate('lyrics')}
                    >
                      <FileText className="w-4 h-4" />
                    </FloatingHotspotNode>
                    <FloatingHotspotNode
                      label="Open Sleep Timer"
                      active={sleepTimer.active}
                      onClick={() => navigate('sleepTimer')}
                    >
                      <Moon className="w-4 h-4" />
                    </FloatingHotspotNode>
                  </div>
                </div>

                {/* Track Title & Floating Actions */}
                <div className="absolute inset-x-3.5 bottom-3.5 flex items-end justify-between gap-2">
                  <button
                    type="button"
                    onClick={() => navigate('album', { album: activeCardTrack.album })}
                    className="min-w-0 text-left cursor-pointer"
                  >
                    <div className="text-[10px] uppercase tracking-[0.16em] text-[#FFBE98] truncate">
                      {activeCardTrack.album}
                    </div>
                    <div className="font-display text-[20px] leading-tight font-semibold text-[#FFF9F6] truncate">
                      {activeCardTrack.title}
                    </div>
                    <div className="text-xs text-[#E5D9F2]/75 truncate">
                      {activeCardTrack.artist}
                    </div>
                  </button>

                  <div className="flex items-center gap-2 shrink-0">
                    <button
                      type="button"
                      aria-label={
                        activeCardTrack.liked
                          ? `Unlike ${activeCardTrack.title}`
                          : `Like ${activeCardTrack.title}`
                      }
                      onClick={() => toggleLikeTrack(activeCardTrack.id)}
                      className="w-10 h-10 rounded-full bg-[#140B1C]/55 border border-[#FFE5D6]/28 backdrop-blur-md flex items-center justify-center text-[#FFF9F6] cursor-pointer hover:scale-105 transition-transform"
                    >
                      <Heart
                        className="w-4 h-4"
                        style={
                          activeCardTrack.liked
                            ? { fill: skin.accent, color: skin.accent }
                            : undefined
                        }
                      />
                    </button>
                    <button
                      type="button"
                      aria-label={`Play ${activeCardTrack.title}`}
                      onClick={() => {
                        if (currentTrack?.id === activeCardTrack.id) {
                          togglePlayPause();
                        } else {
                          playTrack(
                            activeCardTrack.id,
                            albumTracks.map((t) => t.id),
                          );
                        }
                      }}
                      style={{
                        backgroundColor: '#FFF8F4',
                        color: '#140B1C',
                        boxShadow: `0 6px 24px ${rgbaFromHex(skin.accent, 0.45)}`,
                      }}
                      className="w-11 h-11 rounded-full flex items-center justify-center transition-transform duration-150 active:scale-95 cursor-pointer"
                    >
                      {currentTrack?.id === activeCardTrack.id && isPlaying ? (
                        <Pause className="w-4 h-4 fill-current" />
                      ) : (
                        <Play className="w-4 h-4 fill-current ml-0.5" />
                      )}
                    </button>
                  </div>
                </div>
              </div>
            </div>

            {/* Peeking Next Card */}
            {peekCardTrack && (
              <button
                type="button"
                aria-label={`Preview next discovery card: ${peekCardTrack.title}`}
                onClick={() => {
                  setActiveCardIdx((i) => i + 1);
                  if (railTab === 'unplayed') skipDiscoveryPick();
                }}
                style={{
                  border: '1px solid rgba(255, 229, 214, 0.2)',
                  backgroundColor: 'rgba(126, 100, 158, 0.22)',
                }}
                className="w-[82px] h-[272px] shrink-0 rounded-[28px] p-2 opacity-90 hover:opacity-100 transition-opacity cursor-pointer"
              >
                <div className="relative w-full h-full rounded-[20px] overflow-hidden">
                  <img
                    src={peekCardTrack.artworkUrl}
                    alt={peekCardTrack.title}
                    className="w-full h-full object-cover"
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-[#120A19]/90 via-transparent to-transparent" />
                </div>
              </button>
            )}
          </div>
        ) : (
          <div
            className="rounded-[28px] p-5 space-y-4"
            style={{
              backgroundColor: 'rgba(36, 20, 52, 0.54)',
              border: '1px solid rgba(255, 229, 214, 0.18)',
              backdropFilter: 'blur(20px)',
            }}
          >
            <div className="space-y-1">
              <h2 className="font-display text-lg font-semibold text-[#FFF9F6]">
                {isHydrating ? 'Loading your library...' : 'No songs loaded yet'}
              </h2>
              <p className="text-xs leading-relaxed text-[#E5D9F2]/70">
                LULAMA has zero demo tracks. Select audio files or your Music folder from your phone to start listening offline.
              </p>
            </div>
            {!isHydrating && <PhoneMusicPickerButtons compact />}
          </div>
        )}
      </section>

      {/* Quick Studio & Modes Feature Strip */}
      <section className="px-5 pt-4 flex items-center gap-2 overflow-x-auto no-scrollbar">
        <button
          type="button"
          onClick={() => navigate('equaliser')}
          className="h-9 px-3.5 rounded-full bg-white/7 border border-[#FFE5D6]/16 text-xs text-[#FFF9F6]/90 inline-flex items-center gap-1.5 shrink-0 cursor-pointer hover:bg-white/12"
        >
          <Sliders className="w-3.5 h-3.5" style={{ color: skin.accent }} />
          Bass +{bassDb} dB
        </button>
        <button
          type="button"
          onClick={() => navigate('voice')}
          className="h-9 px-3.5 rounded-full bg-white/7 border border-[#FFE5D6]/16 text-xs text-[#FFF9F6]/90 inline-flex items-center gap-1.5 shrink-0 cursor-pointer hover:bg-white/12"
        >
          <Mic className="w-3.5 h-3.5" style={{ color: skin.accent }} />
          Voice
        </button>
        <button
          type="button"
          onClick={() => navigate('lockMode')}
          className="h-9 px-3.5 rounded-full bg-white/7 border border-[#FFE5D6]/16 text-xs text-[#FFF9F6]/90 inline-flex items-center gap-1.5 shrink-0 cursor-pointer hover:bg-white/12"
        >
          <Lock className="w-3.5 h-3.5" style={{ color: skin.accent }} />
          Lock mode
        </button>
        <button
          type="button"
          onClick={() => navigate('queue')}
          className="h-9 px-3.5 rounded-full bg-white/7 border border-[#FFE5D6]/16 text-xs text-[#FFF9F6]/90 inline-flex items-center gap-1.5 shrink-0 cursor-pointer hover:bg-white/12"
        >
          <ListMusic className="w-3.5 h-3.5" style={{ color: skin.accent }} />
          Queue
        </button>
      </section>

      {/* Album Tracklist under the card */}
      {activeCardTrack && (
        <section className="px-5 pt-5">
          <div className="flex items-center justify-between pb-2 border-b border-white/10 text-[11px] uppercase tracking-[0.14em] text-[#E5D9F2]/55">
            <div className="flex items-center gap-3 min-w-0">
              <span>#</span>
              <button
                type="button"
                onClick={() => navigate('album', { album: activeCardTrack.album })}
                className="truncate hover:text-[#FFF9F6] cursor-pointer"
              >
                {activeCardTrack.album}
              </button>
            </div>
            <span>TIME</span>
          </div>
          <div className="divide-y divide-white/8">
            {albumTracks.map((t, idx) => {
              const isCurrent = currentTrack?.id === t.id;
              return (
                <button
                  key={t.id}
                  type="button"
                  onClick={() =>
                    playTrack(
                      t.id,
                      albumTracks.map((x) => x.id),
                    )
                  }
                  className="w-full h-12 flex items-center justify-between gap-3 text-left hover:bg-white/6 rounded-xl px-2 transition-colors cursor-pointer"
                >
                  <div className="flex items-center gap-3 min-w-0">
                    <span
                      className="w-5 text-xs tabular-nums font-medium"
                      style={{
                        color: isCurrent ? skin.accent : 'rgba(229,217,242,0.5)',
                      }}
                    >
                      {formatTrackIndex(idx)}
                    </span>
                    <span
                      className={`text-[14px] truncate ${
                        isCurrent
                          ? 'font-semibold text-[#FFF9F6]'
                          : 'font-normal text-[#FFF9F6]/85'
                      }`}
                    >
                      {t.title}
                    </span>
                  </div>
                  <span className="text-xs text-[#E5D9F2]/55 tabular-nums shrink-0">
                    {formatDuration(t.durationSec)}
                  </span>
                </button>
              );
            })}
          </div>
        </section>
      )}
    </div>
  );
};
