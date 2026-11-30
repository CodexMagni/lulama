import React from 'react';
import { pickContrastingText, rgbaFromHex } from '../core/atmosphere';
import { useLulama } from '../state/LulamaContext';

export const AtmosphereBackground: React.FC<{
  artworkUrl?: string;
  glowColor?: string;
  baseTone?: string;
  children?: React.ReactNode;
}> = ({ artworkUrl, glowColor, baseTone, children }) => {
  const { currentTrack, atmosphereGlow, skin, identity } = useLulama();
  const art = artworkUrl ?? currentTrack?.artworkUrl ?? identity.pageImageUrl;
  const glow = glowColor ?? atmosphereGlow;
  const tone = baseTone ?? skin.tone;

  return (
    <div
      className="relative w-full h-full overflow-hidden flex flex-col"
      style={{
        backgroundColor: tone,
        transition: 'background-color 600ms cubic-bezier(0.22, 1, 0.36, 1)',
      }}
    >
      {/* Pre-blurred artwork layer under measured gradient */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 overflow-hidden"
      >
        <img
          src={art}
          alt=""
          className="w-full h-[58%] object-cover scale-125 opacity-35"
          style={{ filter: 'blur(26px) saturate(0.65)' }}
        />
        <div
          className="absolute inset-0"
          style={{
            background: `linear-gradient(180deg, ${rgbaFromHex(glow, 0.58)} 0%, ${rgbaFromHex(glow, 0.24)} 26%, ${rgbaFromHex(tone, 0.96)} 54%, ${tone} 100%)`,
            transition: 'background 600ms cubic-bezier(0.22, 1, 0.36, 1)',
          }}
        />
      </div>
      <div className="relative z-10 flex-1 flex flex-col min-h-0">{children}</div>
    </div>
  );
};

export const GlassCircleButton: React.FC<
  React.ButtonHTMLAttributes<HTMLButtonElement> & {
    size?: number;
    solidAccent?: boolean;
  }
> = ({ size = 44, solidAccent = false, className = '', style, children, ...rest }) => {
  const { skin } = useLulama();
  const useSolid = solidAccent || skin.buttons === 'solid';
  const accentText = pickContrastingText(skin.accent);

  return (
    <button
      type="button"
      {...rest}
      style={{
        width: size,
        height: size,
        minWidth: size,
        minHeight: size,
        backgroundColor: solidAccent
          ? skin.accent
          : useSolid
            ? 'rgba(255,255,255,0.16)'
            : 'rgba(255,255,255,0.11)',
        color: solidAccent ? accentText : '#FFFFFF',
        border: solidAccent
          ? 'none'
          : '1px solid rgba(255,255,255,0.34)',
        boxShadow: solidAccent
          ? `0 0 28px ${rgbaFromHex(skin.accent, 0.35)}`
          : 'inset 1px 1px 0 rgba(255,255,255,0.22)',
        backdropFilter: 'blur(18px)',
        WebkitBackdropFilter: 'blur(18px)',
        ...style,
      }}
      className={`rounded-full inline-flex items-center justify-center transition-transform duration-150 active:scale-[0.95] cursor-pointer focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-white ${className}`}
    >
      {children}
    </button>
  );
};

export const LimePillButton: React.FC<
  React.ButtonHTMLAttributes<HTMLButtonElement> & {
    variant?: 'accent' | 'glass';
  }
> = ({ variant = 'accent', className = '', style, children, ...rest }) => {
  const { skin } = useLulama();
  const accentInk = pickContrastingText(skin.accent);
  const isAccent = variant === 'accent';

  return (
    <button
      type="button"
      {...rest}
      style={
        isAccent
          ? {
              backgroundColor: skin.accent,
              color: accentInk,
              ...style,
            }
          : {
              backgroundColor: 'rgba(255,255,255,0.11)',
              color: '#FFFFFF',
              border: '1px solid rgba(255,255,255,0.32)',
              backdropFilter: 'blur(18px)',
              WebkitBackdropFilter: 'blur(18px)',
              ...style,
            }
      }
      className={`min-h-[44px] px-5 rounded-full font-medium text-sm inline-flex items-center justify-center gap-2 whitespace-nowrap shrink-0 transition-transform duration-150 active:scale-[0.96] cursor-pointer focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-white ${className}`}
    >
      {children}
    </button>
  );
};

export const GlassSwitch: React.FC<{
  checked: boolean;
  onChange: (next: boolean) => void;
  label: string;
}> = ({ checked, onChange, label }) => {
  const { skin } = useLulama();
  return (
    <button
      type="button"
      role="switch"
      aria-checked={checked}
      aria-label={label}
      onClick={() => onChange(!checked)}
      style={{
        backgroundColor: checked ? skin.accent : 'rgba(255,255,255,0.14)',
        border: checked ? '1px solid transparent' : '1px solid rgba(255,255,255,0.28)',
      }}
      className="relative w-[52px] h-[30px] rounded-full transition-colors duration-200 shrink-0 cursor-pointer focus-visible:outline-2 focus-visible:outline-white"
    >
      <span
        className="block w-[22px] h-[22px] rounded-full transition-transform duration-200"
        style={{
          backgroundColor: checked ? '#030407' : '#FFFFFF',
          transform: checked ? 'translateX(25px)' : 'translateX(3px)',
        }}
      />
    </button>
  );
};
