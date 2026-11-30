import React from 'react';
import {
  Disc3,
  Home,
  ListMusic,
  Pause,
  Play,
  Search,
  Settings,
} from 'lucide-react';
import { pickContrastingText } from '../core/atmosphere';
import { useLulama } from '../state/LulamaContext';
import type { ScreenId } from '../types/lulama';

export const MiniPlayer: React.FC = () => {
  const { currentTrack, isPlaying, togglePlayPause, navigate, skin } = useLulama();
  if (!currentTrack) return null;

  const accentInk = pickContrastingText(skin.accent);

  return (
    <div
      className="mx-4 mb-2.5 h-[60px] rounded-full px-2.5 flex items-center gap-3 border border-white/25 shadow-xl"
      style={{
        backgroundColor: 'rgba(255,255,255,0.11)',
        backdropFilter: 'blur(20px)',
        WebkitBackdropFilter: 'blur(20px)',
      }}
    >
      <button
        type="button"
        onClick={() => navigate('nowPlaying')}
        aria-label={`Open Now Playing: ${currentTrack.title}`}
        className="flex items-center gap-3 flex-1 min-w-0 text-left cursor-pointer focus-visible:outline-2 focus-visible:outline-white rounded-full"
      >
        <img
          src={currentTrack.artworkUrl}
          alt={currentTrack.title}
          className="w-11 h-11 rounded-full object-cover shrink-0 border border-white/20"
        />
        <div className="min-w-0 flex-1">
          <div className="text-[14px] font-semibold text-white truncate">
            {currentTrack.title}
          </div>
          <div className="text-[12px] text-white/65 truncate">
            {currentTrack.artist}
          </div>
        </div>
      </button>
      <button
        type="button"
        aria-label={isPlaying ? 'Pause' : 'Play'}
        onClick={togglePlayPause}
        style={{ backgroundColor: skin.accent, color: accentInk }}
        className="w-11 h-11 rounded-full flex items-center justify-center shrink-0 transition-transform duration-150 active:scale-95 cursor-pointer focus-visible:outline-2 focus-visible:outline-white"
      >
        {isPlaying ? (
          <Pause className="w-4 h-4 fill-current" />
        ) : (
          <Play className="w-4 h-4 fill-current ml-0.5" />
        )}
      </button>
    </div>
  );
};

const NAV_ITEMS: Array<{
  id: ScreenId;
  label: string;
  Icon: React.ComponentType<{ className?: string }>;
}> = [
  { id: 'home', label: 'Home', Icon: Home },
  { id: 'library', label: 'Library', Icon: Disc3 },
  { id: 'playlists', label: 'Playlists', Icon: ListMusic },
  { id: 'search', label: 'Search', Icon: Search },
  { id: 'settings', label: 'Settings', Icon: Settings },
];

export const BottomNav: React.FC = () => {
  const { screen, navigate, skin } = useLulama();
  const accentInk = pickContrastingText(skin.accent);
  const isIconsOnly = skin.nav === 'iconsOnly';

  return (
    <nav
      aria-label="Primary navigation"
      className="mx-4 mb-3 h-[56px] rounded-full px-2 flex items-center justify-between border border-white/25 shadow-2xl"
      style={{
        backgroundColor: 'rgba(12,14,20,0.82)',
        backdropFilter: 'blur(22px)',
        WebkitBackdropFilter: 'blur(22px)',
      }}
    >
      {NAV_ITEMS.map(({ id, label, Icon }) => {
        const active = screen === id;
        return (
          <button
            key={id}
            type="button"
            aria-label={label}
            aria-current={active ? 'page' : undefined}
            onClick={() => navigate(id)}
            style={
              active
                ? { backgroundColor: skin.accent, color: accentInk }
                : { color: 'rgba(255,255,255,0.72)' }
            }
            className={`h-10 rounded-full inline-flex items-center justify-center gap-1.5 transition-all duration-200 cursor-pointer focus-visible:outline-2 focus-visible:outline-white ${
              active && !isIconsOnly ? 'px-4 font-semibold text-xs' : 'w-11 hover:text-white'
            }`}
          >
            <Icon className="w-[18px] h-[18px] shrink-0" />
            {active && !isIconsOnly && (
              <span className="whitespace-nowrap">{label}</span>
            )}
          </button>
        );
      })}
    </nav>
  );
};
