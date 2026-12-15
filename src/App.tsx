import React from 'react';
import {
  Disc3,
  Home,
  LayoutGrid,
  ListMusic,
  Lock,
  Mic,
  Monitor,
  Moon,
  Palette,
  Pause,
  Play,
  Search,
  Settings,
  SkipBack,
  SkipForward,
  Sliders,
  Sparkles,
  UserCheck,
} from 'lucide-react';
import { BottomNav, MiniPlayer } from './components/BottomNav';
import { AtmosphereBackground, GlassCard } from './components/GlassUI';
import { IslandPill } from './components/IslandPill';
import { LulamaMark } from './components/LulamaLogo';
import { PhoneMusicPickerButtons } from './components/PhoneMusicPicker';
import { pickContrastingText, rgbaFromHex } from './core/atmosphere';
import { formatDuration } from './core/durationFormat';
import { spacedWordmark } from './core/identity';
import { AlbumScreen, ArtistScreen } from './screens/AlbumAndArtistScreens';
import { HomeScreen } from './screens/HomeScreen';
import { LibraryScreen, SearchScreen } from './screens/LibraryAndSearchScreens';
import { LandscapeClockScreen, LockModeScreen } from './screens/LockAndLandscapeScreens';
import { LyricsScreen } from './screens/LyricsScreen';
import { NowPlayingScreen } from './screens/NowPlayingScreen';
import { PlaylistsScreen } from './screens/PlaylistsScreen';
import { QueueScreen } from './screens/QueueScreen';
import {
  DesignStudioScreen,
  IdentityStudioScreen,
  SettingsScreen,
} from './screens/SettingsAndStudios';
import { EqualiserScreen, SleepTimerScreen } from './screens/SoundAndSleepScreens';
import { OnboardingScreen, SplashScreen } from './screens/SplashAndOnboarding';
import { VoiceScreen } from './screens/VoiceScreen';
import { LulamaProvider, useLulama } from './state/LulamaContext';
import type { ScreenId } from './types/lulama';

const SHELL_TAB_SCREENS = new Set<ScreenId>([
  'home',
  'library',
  'playlists',
  'search',
  'settings',
]);

const DESKTOP_NAV: Array<{
  id: ScreenId;
  label: string;
  Icon: React.ComponentType<{ className?: string }>;
  group: 'browse' | 'studio' | 'modes';
}> = [
  { id: 'home', label: 'Home', Icon: Home, group: 'browse' },
  { id: 'library', label: 'Library', Icon: Disc3, group: 'browse' },
  { id: 'playlists', label: 'Playlists', Icon: ListMusic, group: 'browse' },
  { id: 'search', label: 'Search', Icon: Search, group: 'browse' },
  { id: 'nowPlaying', label: 'Now Playing', Icon: Sparkles, group: 'browse' },
  { id: 'equaliser', label: 'Equaliser & Bass', Icon: Sliders, group: 'studio' },
  { id: 'sleepTimer', label: 'Sleep Timer', Icon: Moon, group: 'studio' },
  { id: 'voice', label: 'Voice Control', Icon: Mic, group: 'studio' },
  { id: 'designStudio', label: 'Design Studio', Icon: Palette, group: 'studio' },
  { id: 'identityStudio', label: 'Identity Studio', Icon: UserCheck, group: 'studio' },
  { id: 'lockMode', label: 'Lock Mode', Icon: Lock, group: 'modes' },
  { id: 'landscape', label: 'Landscape Clock', Icon: Monitor, group: 'modes' },
  { id: 'settings', label: 'Settings', Icon: Settings, group: 'modes' },
];

const ScreenRouter: React.FC = () => {
  const { screen } = useLulama();

  switch (screen) {
    case 'splash':
      return <SplashScreen />;
    case 'onboarding':
      return <OnboardingScreen />;
    case 'home':
      return <HomeScreen />;
    case 'library':
      return <LibraryScreen />;
    case 'search':
      return <SearchScreen />;
    case 'playlists':
      return <PlaylistsScreen />;
    case 'album':
      return <AlbumScreen />;
    case 'artist':
      return <ArtistScreen />;
    case 'nowPlaying':
      return <NowPlayingScreen />;
    case 'lyrics':
      return <LyricsScreen />;
    case 'queue':
      return <QueueScreen />;
    case 'equaliser':
      return <EqualiserScreen />;
    case 'sleepTimer':
      return <SleepTimerScreen />;
    case 'voice':
      return <VoiceScreen />;
    case 'settings':
      return <SettingsScreen />;
    case 'identityStudio':
      return <IdentityStudioScreen />;
    case 'designStudio':
      return <DesignStudioScreen />;
    case 'lockMode':
      return <LockModeScreen />;
    case 'landscape':
      return <LandscapeClockScreen />;
  }
};

const LulamaShell: React.FC = () => {
  const {
    screen,
    navigate,
    identity,
    skin,
    currentTrack,
    upNextTracks,
    isPlaying,
    positionSec,
    togglePlayPause,
    nextTrack,
    prevTrack,
    playTrack,
    bassDb,
    setBassDb,
    atmosphereGlow,
    toastMessage,
  } = useLulama();

  const showBottomChrome = SHELL_TAB_SCREENS.has(screen);
  const isFullStage =
    screen === 'splash' ||
    screen === 'onboarding' ||
    screen === 'lockMode' ||
    screen === 'landscape';
  const accentInk = pickContrastingText(skin.accent);

  if (isFullStage) {
    return (
      <div
        className="w-full h-screen flex flex-col overflow-hidden"
        style={{ backgroundColor: skin.tone }}
      >
        <div
          className={`mx-auto w-full h-full flex flex-col ${
            screen === 'landscape'
              ? 'max-w-none'
              : 'max-w-[460px] lg:border-x lg:border-[#FFE5D6]/12'
          }`}
        >
          <ScreenRouter />
        </div>
        {toastMessage && (
          <div
            role="status"
            style={{ backgroundColor: '#FFF8F4', color: '#140B1C' }}
            className="fixed bottom-6 left-1/2 -translate-x-1/2 z-50 px-5 py-2 rounded-full text-xs font-semibold shadow-2xl"
          >
            {toastMessage}
          </div>
        )}
      </div>
    );
  }

  return (
    <div
      className="w-full h-screen overflow-hidden flex"
      style={{
        backgroundColor: skin.tone,
        backgroundImage: [
          `radial-gradient(circle at 18% 0%, ${rgbaFromHex(atmosphereGlow, 0.25)} 0%, transparent 48%)`,
          `radial-gradient(circle at 82% 10%, ${rgbaFromHex(skin.accent, 0.16)} 0%, transparent 45%)`,
        ].join(', '),
      }}
    >
      {/* Desktop Left Navigation Rail */}
      <aside
        className="hidden lg:flex w-[268px] shrink-0 flex-col justify-between border-r border-[#FFE5D6]/10 backdrop-blur-2xl p-5"
        style={{ backgroundColor: 'rgba(18, 10, 25, 0.78)' }}
      >
        <div className="space-y-6 overflow-y-auto pr-1">
          <button
            type="button"
            onClick={() => navigate('home')}
            className="flex items-center gap-3 text-left cursor-pointer"
          >
            <LulamaMark size={22} accentColor={skin.accent} />
            <span className="text-xs font-normal text-[#FFF9F6] tracking-[0.34em] truncate">
              {spacedWordmark(identity.appName)}
            </span>
          </button>

          {(
            [
              { title: 'Browse', key: 'browse' },
              { title: 'Studios & Sound', key: 'studio' },
              { title: 'Modes', key: 'modes' },
            ] as const
          ).map((grp) => (
            <div key={grp.key}>
              <div className="text-[10px] uppercase tracking-[0.16em] text-[#E5D9F2]/45 mb-2 px-2">
                {grp.title}
              </div>
              <div className="space-y-1">
                {DESKTOP_NAV.filter((item) => item.group === grp.key).map(
                  ({ id, label, Icon }) => {
                    const active = screen === id;
                    return (
                      <button
                        key={id}
                        type="button"
                        onClick={() => navigate(id)}
                        style={
                          active
                            ? {
                                backgroundColor: '#FFF8F4',
                                color: '#140B1C',
                                boxShadow: `0 6px 20px ${rgbaFromHex(skin.accent, 0.24)}`,
                              }
                            : undefined
                        }
                        className={`w-full h-10 px-3.5 rounded-full flex items-center gap-3 text-xs font-medium transition-all cursor-pointer ${
                          active
                            ? 'font-semibold'
                            : 'text-[#E5D9F2]/75 hover:text-[#FFF9F6] hover:bg-white/8'
                        }`}
                      >
                        <Icon className="w-4 h-4 shrink-0" />
                        <span className="truncate">{label}</span>
                      </button>
                    );
                  },
                )}
              </div>
            </div>
          ))}
        </div>

        <button
          type="button"
          onClick={() => navigate('onboarding')}
          className="mt-4 h-10 px-3.5 rounded-full bg-white/7 border border-[#FFE5D6]/16 text-xs text-[#E5D9F2]/80 hover:text-[#FFF9F6] inline-flex items-center gap-2 cursor-pointer"
        >
          <LayoutGrid className="w-3.5 h-3.5" /> Replay welcome orbit
        </button>
      </aside>

      {/* Center Interactive Player Viewport */}
      <main className="flex-1 min-w-0 h-full flex justify-center overflow-hidden">
        <div className="w-full max-w-[460px] lg:max-w-[520px] h-full flex flex-col lg:border-x lg:border-[#FFE5D6]/12 relative overflow-hidden">
          <AtmosphereBackground>
            <IslandPill />
            <div className="flex-1 flex flex-col min-h-0">
              <ScreenRouter />
            </div>
            {showBottomChrome && (
              <div className="shrink-0">
                <MiniPlayer />
                <BottomNav />
              </div>
            )}
          </AtmosphereBackground>
        </div>
      </main>

      {/* Desktop Right Studio Rail: Live Deck & Quick Bass */}
      <aside
        className="hidden xl:flex w-[320px] shrink-0 flex-col justify-between border-l border-[#FFE5D6]/10 backdrop-blur-2xl p-5 overflow-y-auto"
        style={{ backgroundColor: 'rgba(18, 10, 25, 0.78)' }}
      >
        <div className="space-y-6">
          {currentTrack ? (
            <GlassCard className="p-4 space-y-3.5">
              <div className="flex items-center justify-between">
                <span className="text-[10px] uppercase tracking-[0.16em] text-[#E5D9F2]/55">
                  ACTIVE DECK
                </span>
                <button
                  type="button"
                  onClick={() => navigate('nowPlaying')}
                  className="text-xs font-medium hover:underline cursor-pointer"
                  style={{ color: skin.accent }}
                >
                  Expand
                </button>
              </div>
              <div className="flex items-center gap-3">
                <img
                  src={currentTrack.artworkUrl}
                  alt={currentTrack.title}
                  className="w-14 h-14 rounded-2xl object-cover shrink-0 border border-[#FFE5D6]/20"
                />
                <div className="min-w-0">
                  <div className="text-sm font-semibold text-[#FFF9F6] truncate">
                    {currentTrack.title}
                  </div>
                  <div className="text-xs text-[#E5D9F2]/65 truncate">
                    {currentTrack.artist}
                  </div>
                  <div className="text-[11px] tabular-nums text-[#E5D9F2]/50 mt-0.5">
                    {formatDuration(positionSec)} / {formatDuration(currentTrack.durationSec)}
                  </div>
                </div>
              </div>
              <div className="flex items-center justify-center gap-3 pt-1">
                <button
                  type="button"
                  aria-label="Deck previous"
                  onClick={prevTrack}
                  className="w-9 h-9 rounded-full bg-white/8 border border-[#FFE5D6]/15 flex items-center justify-center text-[#FFF9F6] cursor-pointer hover:bg-white/14"
                >
                  <SkipBack className="w-4 h-4 fill-current" />
                </button>
                <button
                  type="button"
                  aria-label={isPlaying ? 'Deck pause' : 'Deck play'}
                  onClick={togglePlayPause}
                  style={{
                    backgroundColor: '#FFF8F4',
                    color: '#140B1C',
                    boxShadow: `0 6px 20px ${rgbaFromHex(skin.accent, 0.32)}`,
                  }}
                  className="w-11 h-11 rounded-full flex items-center justify-center cursor-pointer transition-transform active:scale-95"
                >
                  {isPlaying ? (
                    <Pause className="w-4 h-4 fill-current" />
                  ) : (
                    <Play className="w-4 h-4 fill-current ml-0.5" />
                  )}
                </button>
                <button
                  type="button"
                  aria-label="Deck next"
                  onClick={nextTrack}
                  className="w-9 h-9 rounded-full bg-white/8 border border-[#FFE5D6]/15 flex items-center justify-center text-[#FFF9F6] cursor-pointer hover:bg-white/14"
                >
                  <SkipForward className="w-4 h-4 fill-current" />
                </button>
              </div>
            </GlassCard>
          ) : (
            <GlassCard className="p-4 space-y-3">
              <div className="text-[10px] uppercase tracking-[0.16em] text-[#E5D9F2]/55">
                PHONE LIBRARY
              </div>
              <p className="text-xs text-[#E5D9F2]/70 leading-relaxed">
                Load your own audio files or Music folder to start listening offline.
              </p>
              <PhoneMusicPickerButtons compact />
            </GlassCard>
          )}

          {/* Quick Bass Control */}
          <GlassCard className="p-4 space-y-2.5">
            <div className="flex items-center justify-between">
              <span className="text-[10px] uppercase tracking-[0.16em] text-[#E5D9F2]/55">
                BASS BOOST
              </span>
              <span
                className="text-xs font-semibold tabular-nums"
                style={{ color: skin.accent }}
              >
                {bassDb > 0 ? `+${bassDb} dB` : "Off"}
              </span>
            </div>
            <input
              type="range"
              min={0}
              max={12}
              value={bassDb}
              onChange={(e) => setBassDb(Number(e.target.value))}
              aria-label="Quick bass boost dB"
              className="w-full lulama-slider cursor-pointer"
            />
          </GlassCard>

          {/* Up Next 3 */}
          <div>
            <div className="flex items-center justify-between mb-2.5">
              <span className="text-[10px] uppercase tracking-[0.16em] text-[#E5D9F2]/55">
                UP NEXT · {Math.min(3, upNextTracks.length)}
              </span>
              <button
                type="button"
                onClick={() => navigate('queue')}
                className="text-xs text-[#E5D9F2]/75 hover:text-[#FFF9F6] cursor-pointer"
              >
                Open queue
              </button>
            </div>
            <div className="space-y-2">
              {upNextTracks.slice(0, 3).map((t) => (
                <button
                  key={t.id}
                  type="button"
                  onClick={() => playTrack(t.id)}
                  className="w-full p-2.5 rounded-2xl bg-white/6 hover:bg-white/12 border border-[#FFE5D6]/14 flex items-center gap-3 text-left cursor-pointer transition-colors"
                >
                  <img
                    src={t.artworkUrl}
                    alt={t.title}
                    className="w-10 h-10 rounded-xl object-cover shrink-0"
                  />
                  <div className="min-w-0 flex-1">
                    <div className="text-xs font-semibold text-[#FFF9F6] truncate">
                      {t.title}
                    </div>
                    <div className="text-[11px] text-[#E5D9F2]/60 truncate">
                      {t.artist}
                    </div>
                  </div>
                </button>
              ))}
            </div>
          </div>
        </div>

        <div className="pt-4 border-t border-white/10 text-[11px] text-[#E5D9F2]/45">
          Violet + Peach Edition · 100% offline · Web Audio EQ
        </div>
      </aside>

      {toastMessage && (
        <div
          role="status"
          style={{ backgroundColor: skin.accent, color: accentInk }}
          className="fixed bottom-6 left-1/2 -translate-x-1/2 z-50 px-5 py-2 rounded-full text-xs font-semibold shadow-2xl"
        >
          {toastMessage}
        </div>
      )}
    </div>
  );
};

export default function App() {
  return (
    <LulamaProvider>
      <LulamaShell />
    </LulamaProvider>
  );
}
