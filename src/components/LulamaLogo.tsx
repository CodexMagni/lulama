import React from 'react';
import { DEFAULT_PERSON_ART } from '../core/brand';
import type { AppIconOption } from '../types/lulama';

interface LulamaMarkProps {
  size?: number;
  accentColor?: string;
  barColor?: string;
  className?: string;
}

/**
 * 6-bar waveform mark: heights 6 / 14 / 24 / 16 / 10 / 4 out of 24.
 * Last bar is accent lime (#D4FF24).
 */
export const LulamaMark: React.FC<LulamaMarkProps> = ({
  size = 24,
  accentColor = '#D4FF24',
  barColor = '#FFFFFF',
  className = '',
}) => {
  const heights = [6, 14, 24, 16, 10, 4];
  const width = Math.round((size * 34) / 24);
  return (
    <svg
      width={width}
      height={size}
      viewBox="0 0 34 24"
      fill="none"
      aria-hidden="true"
      className={className}
    >
      {heights.map((h, idx) => {
        const x = idx * 6;
        const y = (24 - h) / 2;
        const fill = idx === heights.length - 1 ? accentColor : barColor;
        return (
          <rect
            key={idx}
            x={x}
            y={y}
            width={3.6}
            height={h}
            rx={1.8}
            fill={fill}
          />
        );
      })}
    </svg>
  );
};

export const AppIconBadge: React.FC<{
  variant: AppIconOption;
  size?: number;
  selected?: boolean;
}> = ({ variant, size = 56, selected = false }) => {
  const ring = selected ? 'ring-2 ring-white ring-offset-2 ring-offset-[#030407]' : '';
  if (variant === 'person') {
    return (
      <div
        style={{ width: size, height: size }}
        className={`rounded-2xl overflow-hidden bg-[#030407] shrink-0 ${ring}`}
      >
        <img
          src={DEFAULT_PERSON_ART}
          alt="Person artwork app icon"
          className="w-full h-full object-cover"
        />
      </div>
    );
  }

  const palette: Record<Exclude<AppIconOption, 'person'>, { bg: string; bar: string; accent: string }> = {
    black: { bg: '#080808', bar: '#FFFFFF', accent: '#D4FF24' },
    white: { bg: '#FFFFFF', bar: '#080808', accent: '#1558C9' },
    cobalt: { bg: '#1558C9', bar: '#FFFFFF', accent: '#D4FF24' },
    lime: { bg: '#D4FF24', bar: '#030407', accent: '#030407' },
  };
  const cfg = palette[variant];
  return (
    <div
      style={{ width: size, height: size, backgroundColor: cfg.bg }}
      className={`rounded-2xl flex items-center justify-center border border-white/15 shrink-0 ${ring}`}
    >
      <LulamaMark size={Math.round(size * 0.42)} barColor={cfg.bar} accentColor={cfg.accent} />
    </div>
  );
};
