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
import { pickContrastingText, rgbaFromHex } from '../core/atmosphere';
import { useLulama } from '../state/LulamaContext';
import type { ScreenId } from '../types/lulama';

export const MiniPlayer: React.FC = () => {
  const { currentTrack, isPlaying, positionSec, togglePlayPause, navigate, skin } =
    useLulama();
  if (!currentTrack) return null;

  const accentInk = pickContrastingText(skin.accent);
  const progress = Math.max(
    0,
    Math.min(100, (positionSec / Math.max(1, currentTrack.durationSec)) * 100),
  );

  return (
    <div
      className="relative mx-4 mb-2.5 h-[62px] rounded-full px-2.5 flex items-center gap-3 overflow-hidden shadow-2xl"
      style={{
        backgroundColor: 'rgba(30, 16, 44, 0.72)',
        border: '1px solid rgba(255, 229, 214, 0.2)',
        backdropFilter: 'blur(24px)',
        WebkitBackdropFilter: 'blur(24px)',
      }}
    >
      <button
        type="button"
        onClick={() => navigate('nowPlaying')}
        aria-label={`Open Now Playing: ${currentTrack.title}`}
        className="flex items-center gap-3 flex-1 min-w-0 text-left cursor-pointer focus-visible:outline-2 focus-visible:outline-[#FFBE98] rounded-full"
      >
        <div
          className="relative w-11 h-11 rounded-full p-[1.5px] shrink-0"
          style={{
            background: `linear-gradient(135deg, ${skin.accent}, ${skin.glow})`,
          }}
        >
          <img
            src={currentTrack.artworkUrl}
            alt={currentTrack.title}
            className="w-full h-full rounded-full object-cover"
          />
        </div>
        <div className="min-w-0 flex-1">
          <div className="text-[14px] font-semibold text-[#FFF9F6] truncate">
            {currentTrack.title}
          </div>
          <div className="text-[11px] text-[#E5D9F2]/70 truncate">
            {currentTrack.artist}
          </div>
        </div>
      </button>
      <button
        type="button"
        aria-label={isPlaying ? 'Pause' : 'Play'}
        onClick={togglePlayPause}
        style={{
          backgroundColor: '#FFF8F4',
          color: '#140B1C',
          boxShadow: `0 4px 16px ${rgbaFromHex(skin.accent, 0.35)}`,
        }}
        className="w-11 h-11 rounded-full flex items-center justify-center shrink-0 transition-transform duration-150 active:scale-95 cursor-pointer focus-visible:outline-2 focus-visible:outline-[#FFBE98]"
      >
        {isPlaying ? (
          <Pause className="w-4 h-4 fill-current" />
        ) : (
          <Play className="w-4 h-4 fill-current ml-0.5" style={{ color: accentInk === '#030407' ? '#140B1C' : '#140B1C' }} />
        )}
      </button>

      {/* Subtle Violet-to-Peach progress hair-line along bottom */}
      <div className="pointer-events-none absolute inset-x-5 bottom-0 h-[2px] bg-white/10 overflow-hidden rounded-full">
        <div
          className="h-full rounded-full transition-all duration-300"
          style={{
            width: `${progress}%`,
            background: `linear-gradient(90deg, ${skin.glow}, ${skin.accent})`,
          }}
        />
      </div>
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
  const isIconsOnly = skin.nav === 'iconsOnly';

  return (
    <nav
      aria-label="Primary navigation"
      className="mx-4 mb-3 flex items-center justify-center"
    >
      <div
        className="w-full h-[60px] rounded-full px-2.5 flex items-center justify-between shadow-2xl"
        style={{
          backgroundColor: 'rgba(18, 10, 26, 0.78)',
          border: '1px solid rgba(255, 229, 214, 0.18)',
          backdropFilter: 'blur(24px)',
          WebkitBackdropFilter: 'blur(24px)',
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
                  ? {
                      backgroundColor: '#FFF8F4',
                      color: '#140B1C',
                      boxShadow: `0 6px 20px ${rgbaFromHex(skin.accent, 0.35)}`,
                    }
                  : {
                      backgroundColor: isIconsOnly
                        ? 'rgba(255, 244, 238, 0.08)'
                        : 'transparent',
                      color: 'rgba(255, 248, 244, 0.72)',
                      border: isIconsOnly
                        ? '1px solid rgba(255, 229, 214, 0.14)'
                        : 'none',
                    }
              }
              className={`h-11 rounded-full inline-flex items-center justify-center gap-1.5 transition-all duration-200 cursor-pointer focus-visible:outline-2 focus-visible:outline-[#FFBE98] ${
                active && !isIconsOnly
                  ? 'px-4 font-semibold text-xs'
                  : 'w-11 hover:text-white'
              }`}
            >
              <Icon className="w-[18px] h-[18px] shrink-0" />
              {active && !isIconsOnly && (
                <span className="whitespace-nowrap">{label}</span>
              )}
            </button>
          );
        })}
      </div>
    </nav>
  );
};
