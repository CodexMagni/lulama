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
  const accent = skin.accent;

  return (
    <div
      className="relative w-full h-full overflow-hidden flex flex-col"
      style={{
        backgroundColor: tone,
        transition: 'background-color 600ms cubic-bezier(0.22, 1, 0.36, 1)',
      }}
    >
      {/* Pre-blurred artwork layer under dual-aura Violet + Peach gradient */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 overflow-hidden"
      >
        <img
          src={art}
          alt=""
          className="w-full h-[62%] object-cover scale-125 opacity-32"
          style={{ filter: 'blur(30px) saturate(0.78)' }}
        />
        {/* Upper sunlit Peach Fuzz + Pantone Violet atmospheric bloom */}
        <div
          className="absolute inset-0"
          style={{
            background: [
              `radial-gradient(circle at 82% 8%, ${rgbaFromHex(accent, 0.28)} 0%, transparent 48%)`,
              `radial-gradient(circle at 22% 14%, ${rgbaFromHex(glow, 0.56)} 0%, transparent 56%)`,
              `linear-gradient(180deg, ${rgbaFromHex(glow, 0.42)} 0%, ${rgbaFromHex(tone, 0.88)} 46%, ${tone} 88%)`,
            ].join(', '),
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
    variant?: 'glass' | 'cream' | 'accent';
  }
> = ({
  size = 44,
  solidAccent = false,
  variant,
  className = '',
  style,
  children,
  ...rest
}) => {
  const { skin } = useLulama();
  const resolvedVariant =
    variant ?? (solidAccent ? 'accent' : skin.buttons === 'solid' ? 'cream' : 'glass');
  const accentText = pickContrastingText(skin.accent);

  const bgStyle: React.CSSProperties =
    resolvedVariant === 'accent'
      ? {
          backgroundColor: skin.accent,
          color: accentText,
          border: 'none',
          boxShadow: `0 8px 28px ${rgbaFromHex(skin.accent, 0.38)}`,
        }
      : resolvedVariant === 'cream'
        ? {
            backgroundColor: '#FFF8F4',
            color: '#140B1C',
            border: '1px solid rgba(255,255,255,0.85)',
            boxShadow: `0 8px 24px ${rgbaFromHex(skin.accent, 0.26)}`,
          }
        : {
            backgroundColor: 'rgba(255, 244, 238, 0.09)',
            color: '#FFF9F6',
            border: '1px solid rgba(255, 229, 214, 0.22)',
            boxShadow:
              'inset 0 1px 1px rgba(255, 248, 244, 0.22), 0 8px 24px rgba(10, 4, 18, 0.28)',
          };

  return (
    <button
      type="button"
      {...rest}
      style={{
        width: size,
        height: size,
        minWidth: size,
        minHeight: size,
        backdropFilter: 'blur(20px)',
        WebkitBackdropFilter: 'blur(20px)',
        ...bgStyle,
        ...style,
      }}
      className={`rounded-full inline-flex items-center justify-center transition-all duration-150 active:scale-[0.94] hover:brightness-110 cursor-pointer focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#FFBE98] ${className}`}
    >
      {children}
    </button>
  );
};

export const LimePillButton: React.FC<
  React.ButtonHTMLAttributes<HTMLButtonElement> & {
    variant?: 'accent' | 'glass' | 'cream';
  }
> = ({ variant = 'accent', className = '', style, children, ...rest }) => {
  const { skin } = useLulama();
  const accentInk = pickContrastingText(skin.accent);

  const variantStyle: React.CSSProperties =
    variant === 'cream'
      ? {
          backgroundColor: '#FFF8F4',
          color: '#140B1C',
          boxShadow: `0 10px 28px ${rgbaFromHex(skin.accent, 0.22)}`,
        }
      : variant === 'accent'
        ? {
            background: `linear-gradient(135deg, ${skin.accent} 0%, ${rgbaFromHex(skin.accent, 0.88)} 100%)`,
            color: accentInk,
            boxShadow: `0 10px 28px ${rgbaFromHex(skin.accent, 0.28)}`,
          }
        : {
            backgroundColor: 'rgba(255, 244, 238, 0.09)',
            color: '#FFF9F6',
            border: '1px solid rgba(255, 229, 214, 0.22)',
            backdropFilter: 'blur(20px)',
            WebkitBackdropFilter: 'blur(20px)',
          };

  return (
    <button
      type="button"
      {...rest}
      style={{
        ...variantStyle,
        ...style,
      }}
      className={`min-h-[44px] px-5 rounded-full font-semibold text-sm inline-flex items-center justify-center gap-2 whitespace-nowrap shrink-0 transition-all duration-150 active:scale-[0.96] hover:brightness-105 cursor-pointer focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#FFBE98] ${className}`}
    >
      {children}
    </button>
  );
};

export const FilterPill: React.FC<
  React.ButtonHTMLAttributes<HTMLButtonElement> & {
    active?: boolean;
  }
> = ({ active = false, className = '', style, children, ...rest }) => {
  const { skin } = useLulama();
  return (
    <button
      type="button"
      {...rest}
      style={
        active
          ? {
              backgroundColor: '#FFF8F4',
              color: '#140B1C',
              boxShadow: `0 6px 20px ${rgbaFromHex(skin.accent, 0.22)}`,
              ...style,
            }
          : {
              backgroundColor: 'rgba(255, 244, 238, 0.08)',
              color: 'rgba(255, 248, 244, 0.82)',
              border: '1px solid rgba(255, 229, 214, 0.16)',
              backdropFilter: 'blur(16px)',
              WebkitBackdropFilter: 'blur(16px)',
              ...style,
            }
      }
      className={`h-9 px-4 rounded-full text-xs font-medium whitespace-nowrap shrink-0 transition-all duration-150 active:scale-[0.96] cursor-pointer ${
        active ? 'font-semibold' : 'hover:bg-white/14'
      } ${className}`}
    >
      {children}
    </button>
  );
};

export const FloatingHotspotNode: React.FC<{
  label: string;
  active?: boolean;
  onClick: () => void;
  children: React.ReactNode;
  className?: string;
}> = ({ label, active = false, onClick, children, className = '' }) => {
  const { skin } = useLulama();
  return (
    <button
      type="button"
      aria-label={label}
      title={label}
      onClick={onClick}
      style={
        active
          ? {
              backgroundColor: '#FFF8F4',
              color: '#140B1C',
              boxShadow: `0 0 24px ${rgbaFromHex(skin.accent, 0.55)}`,
            }
          : {
              backgroundColor: 'rgba(24, 13, 36, 0.46)',
              color: '#FFF9F6',
              border: '1px solid rgba(255, 229, 214, 0.34)',
              boxShadow: `0 0 18px ${rgbaFromHex(skin.accent, 0.22)}`,
              backdropFilter: 'blur(14px)',
              WebkitBackdropFilter: 'blur(14px)',
            }
      }
      className={`w-10 h-10 rounded-full flex items-center justify-center transition-transform duration-150 hover:scale-110 active:scale-95 cursor-pointer ${className}`}
    >
      {children}
    </button>
  );
};

export const GlassCard: React.FC<{
  children: React.ReactNode;
  className?: string;
  style?: React.CSSProperties;
}> = ({ children, className = '', style }) => (
  <div
    style={{
      backgroundColor: 'rgba(36, 20, 52, 0.52)',
      border: '1px solid rgba(255, 229, 214, 0.16)',
      backdropFilter: 'blur(22px)',
      WebkitBackdropFilter: 'blur(22px)',
      ...style,
    }}
    className={`rounded-[26px] ${className}`}
  >
    {children}
  </div>
);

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
        background: checked
          ? `linear-gradient(135deg, ${skin.accent} 0%, ${skin.glow} 100%)`
          : 'rgba(255, 244, 238, 0.12)',
        border: checked ? '1px solid rgba(255,248,244,0.35)' : '1px solid rgba(255,229,214,0.22)',
      }}
      className="relative w-[50px] h-[28px] rounded-full transition-all duration-200 shrink-0 cursor-pointer focus-visible:outline-2 focus-visible:outline-[#FFBE98]"
    >
      <span
        className="block w-[20px] h-[20px] rounded-full shadow-md transition-transform duration-200"
        style={{
          backgroundColor: '#FFF8F4',
          transform: checked ? 'translateX(24px)' : 'translateX(3px)',
        }}
      />
    </button>
  );
};
