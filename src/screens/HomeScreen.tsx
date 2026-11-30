import React, { useEffect, useMemo, useState } from 'react';
import { Heart, ListMusic, Pause, Play, RefreshCw, Search } from 'lucide-react';
import { GlassCircleButton } from '../components/GlassUI';
import { LulamaMark } from '../components/LulamaLogo';
import { PhoneMusicPickerButtons } from '../components/PhoneMusicPicker';
import { pickContrastingText } from '../core/atmosphere';
import { formatDuration, formatTrackIndex } from '../core/durationFormat';
import { spacedWordmark } from '../core/identity';
import { useLulama } from '../state/LulamaContext';

type HomeRailTab = 'recent' | 'unplayed' | 'top';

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
      return unplayed.length > 0 ? unplayed : tracks.slice(0, 5);
    }
    if (railTab === 'recent') {
      return [...tracks]
        .sort((a, b) => (b.lastPlayedAt ?? b.addedAt) - (a.lastPlayedAt ?? a.addedAt))
        .slice(0, 6);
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
          : 'Your most played';

  const accentInk = pickContrastingText(skin.accent);
  const displayGreetingName = identity.greetingName.trim() || 'there';

  return (
    <div className="flex-1 flex flex-col min-h-0 overflow-y-auto pb-4">
      {/* Header: Logo + spaced app name + Search & Queue */}
      <header className="px-5 pt-2 pb-3 flex items-center justify-between gap-3">
        <div className="flex items-center gap-2.5 min-w-0">
          <LulamaMark size={20} accentColor={skin.accent} />
          <span className="text-[13px] font-normal text-white tracking-[0.34em] truncate">
            {spacedWordmark(identity.appName)}
          </span>
        </div>
        <div className="flex items-center gap-2 shrink-0">
          <GlassCircleButton
            size={42}
            aria-label="Search library"
            onClick={() => navigate('search')}
          >
            <Search className="w-[18px] h-[18px]" />
          </GlassCircleButton>
          <GlassCircleButton
            size={42}
            aria-label="Open queue"
            onClick={() => navigate('queue')}
          >
            <ListMusic className="w-[18px] h-[18px]" />
          </GlassCircleButton>
        </div>
      </header>

      {/* Greeting + Motivational Line */}
      <section className="px-5 pb-3">
        <h1 className="font-display text-[36px] leading-[1.08] tracking-[-0.03em] text-white">
          <span className="font-medium">Hi, </span>
          <span className="font-light text-white/62">{displayGreetingName}</span>
        </h1>
        <button
          type="button"
          onClick={refreshQuote}
          title="Tap for another motivating line"
          className="mt-1 text-left text-[13px] text-white/75 hover:text-white transition-colors cursor-pointer"
        >
          {typedQuote}
        </button>
      </section>

      {/* Main Vinyl-Arc Carousel Area with Vertical Side Tabs */}
      <section className="flex items-stretch px-2 gap-1">
        {/* Left Vertical Rotated Tabs */}
        <div
          role="tablist"
          aria-label="Home discovery sections"
          className="w-8 shrink-0 flex flex-col items-center justify-around py-6"
        >
          {(
            [
              { id: 'recent', label: 'Recent' },
              { id: 'unplayed', label: 'Unplayed' },
              { id: 'top', label: 'Top' },
            ] as const
          ).map((t) => {
            const active = railTab === t.id;
            return (
              <button
                key={t.id}
                role="tab"
                type="button"
                aria-selected={active}
                onClick={() => setRailTab(t.id)}
                className={`-rotate-90 whitespace-nowrap text-[13px] tracking-wide transition-colors cursor-pointer py-1 px-2 ${
                  active ? 'font-medium text-white' : 'font-light text-white/55 hover:text-white/80'
                }`}
              >
                {t.label}
              </button>
            );
          })}
        </div>

        {/* Right: Caption + Carousel OR Phone Music Picker when library is empty */}
        <div className="flex-1 min-w-0 pr-3">
          <div className="flex items-center justify-between gap-2 mb-2.5 pr-2">
            <button
              type="button"
              onClick={tracks.length > 0 && railTab === 'unplayed' ? skipDiscoveryPick : undefined}
              className="h-8 px-3.5 rounded-full bg-white/10 border border-white/25 text-[11px] font-medium text-white backdrop-blur-md inline-flex items-center gap-1.5 cursor-pointer truncate max-w-[205px]"
            >
              <span className="truncate">{captionLabel}</span>
              {tracks.length > 0 && railTab === 'unplayed' && (
                <RefreshCw className="w-3 h-3 shrink-0 opacity-75" />
              )}
            </button>
            {tracks.length > 0 && railTab === 'unplayed' && (
              <span className="text-[11px] text-white/65 tabular-nums whitespace-nowrap">
                New pick in {formatDuration(discoveryCountdownSec)}
              </span>
            )}
          </div>

          {activeCardTrack ? (
            <div className="flex items-stretch gap-3.5 overflow-hidden">
              {/* Active Art-Filled Frame Card */}
              <div
                style={{
                  backgroundColor:
                    skin.homeCard === 'artFilledFrame'
                      ? activeCardTrack.palette.vibrant
                      : 'rgba(255,255,255,0.12)',
                  transition: 'background-color 600ms cubic-bezier(0.22, 1, 0.36, 1)',
                }}
                className="w-[220px] h-[266px] shrink-0 rounded-[28px] p-2.5 shadow-2xl"
              >
                <div className="relative w-full h-full rounded-[20px] overflow-hidden bg-[#030407]">
                  <img
                    src={activeCardTrack.artworkUrl}
                    alt={activeCardTrack.title}
                    className="w-full h-full object-cover"
                  />
                  <div
                    aria-hidden="true"
                    className="absolute inset-0"
                    style={{
                      background:
                        'linear-gradient(180deg, rgba(3,4,7,0) 35%, rgba(3,4,7,0.82) 100%)',
                    }}
                  />
                  <button
                    type="button"
                    onClick={() => navigate('album', { album: activeCardTrack.album })}
                    className="absolute inset-x-3 bottom-16 text-center cursor-pointer"
                  >
                    <div className="font-display text-[19px] font-semibold text-white truncate">
                      {activeCardTrack.title}
                    </div>
                    <div className="text-xs text-white/75 truncate">
                      {activeCardTrack.artist}
                    </div>
                  </button>

                  <div className="absolute inset-x-3 bottom-3 flex items-center justify-between">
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
                      style={{ backgroundColor: skin.accent, color: accentInk }}
                      className="w-11 h-11 rounded-full flex items-center justify-center shadow-lg transition-transform duration-150 active:scale-95 cursor-pointer"
                    >
                      {currentTrack?.id === activeCardTrack.id && isPlaying ? (
                        <Pause className="w-4 h-4 fill-current" />
                      ) : (
                        <Play className="w-4 h-4 fill-current ml-0.5" />
                      )}
                    </button>
                    <button
                      type="button"
                      aria-label={
                        activeCardTrack.liked
                          ? `Unlike ${activeCardTrack.title}`
                          : `Like ${activeCardTrack.title}`
                      }
                      onClick={() => toggleLikeTrack(activeCardTrack.id)}
                      className="w-11 h-11 rounded-full bg-white/12 border border-white/25 backdrop-blur-md flex items-center justify-center text-white cursor-pointer"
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
                    backgroundColor: peekCardTrack.palette.vibrant,
                    transition: 'background-color 600ms ease',
                  }}
                  className="w-[140px] h-[266px] shrink-0 rounded-[28px] p-2.5 opacity-90 hover:opacity-100 transition-opacity cursor-pointer"
                >
                  <div className="relative w-full h-full rounded-[20px] overflow-hidden">
                    <img
                      src={peekCardTrack.artworkUrl}
                      alt={peekCardTrack.title}
                      className="w-full h-full object-cover"
                    />
                    <div className="absolute inset-0 bg-gradient-to-t from-black/75 via-transparent to-transparent" />
                  </div>
                </button>
              )}
            </div>
          ) : (
            <div className="rounded-[26px] bg-white/6 border border-white/18 backdrop-blur-lg p-5 space-y-4">
              <div className="space-y-1">
                <h2 className="font-display text-lg font-semibold text-white">
                  {isHydrating ? 'Loading your library...' : 'No songs loaded yet'}
                </h2>
                <p className="text-xs leading-relaxed text-white/65">
                  LULAMA has zero demo tracks. Select audio files or your Music folder from your phone to start listening offline.
                </p>
              </div>
              {!isHydrating && <PhoneMusicPickerButtons compact />}
            </div>
          )}
        </div>
      </section>

      {/* Album Tracklist under the card */}
      {activeCardTrack && (
        <section className="px-5 pt-5">
          <div className="flex items-center justify-between pb-2 border-b border-white/10 text-[11px] uppercase tracking-[0.14em] text-white/55">
            <div className="flex items-center gap-3 min-w-0">
              <span>#</span>
              <button
                type="button"
                onClick={() => navigate('album', { album: activeCardTrack.album })}
                className="truncate hover:text-white cursor-pointer"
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
                  className="w-full h-12 flex items-center justify-between gap-3 text-left hover:bg-white/5 rounded-lg px-1 transition-colors cursor-pointer"
                >
                  <div className="flex items-center gap-3 min-w-0">
                    <span
                      className="w-5 text-xs tabular-nums"
                      style={{ color: isCurrent ? skin.accent : 'rgba(255,255,255,0.5)' }}
                    >
                      {formatTrackIndex(idx)}
                    </span>
                    <span
                      className={`text-[14px] truncate ${
                        isCurrent ? 'font-semibold text-white' : 'font-normal text-white/85'
                      }`}
                    >
                      {t.title}
                    </span>
                  </div>
                  <span className="text-xs text-white/55 tabular-nums shrink-0">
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
