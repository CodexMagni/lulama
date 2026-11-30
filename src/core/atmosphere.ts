import type { PaletteColors } from '../types/lulama';

export interface Rgb {
  r: number;
  g: number;
  b: number;
}

export function normalizeHex(hex: string): string | null {
  const clean = hex.trim().replace(/^#/, '');
  if (/^[0-9a-fA-F]{3}$/.test(clean)) {
    const expanded = clean
      .split('')
      .map((c) => c + c)
      .join('');
    return `#${expanded.toUpperCase()}`;
  }
  if (/^[0-9a-fA-F]{6}$/.test(clean)) {
    return `#${clean.toUpperCase()}`;
  }
  return null;
}

export function hexToRgb(hex: string): Rgb {
  const norm = normalizeHex(hex) ?? '#030407';
  const raw = norm.slice(1);
  return {
    r: parseInt(raw.slice(0, 2), 16),
    g: parseInt(raw.slice(2, 4), 16),
    b: parseInt(raw.slice(4, 6), 16),
  };
}

export function rgbToHex({ r, g, b }: Rgb): string {
  const clamp = (n: number) => Math.max(0, Math.min(255, Math.round(n)));
  return (
    '#' +
    [clamp(r), clamp(g), clamp(b)]
      .map((v) => v.toString(16).padStart(2, '0'))
      .join('')
      .toUpperCase()
  );
}

export function rgbaFromHex(hex: string, alpha: number): string {
  const { r, g, b } = hexToRgb(hex);
  const a = Math.max(0, Math.min(1, alpha));
  return `rgba(${r}, ${g}, ${b}, ${a})`;
}

export function mixColors(hexA: string, hexB: string, t: number): string {
  const ratio = Math.max(0, Math.min(1, t));
  const a = hexToRgb(hexA);
  const b = hexToRgb(hexB);
  return rgbToHex({
    r: a.r + (b.r - a.r) * ratio,
    g: a.g + (b.g - a.g) * ratio,
    b: a.b + (b.b - a.b) * ratio,
  });
}

function srgbToLinear(channel: number): number {
  const c = channel / 255;
  return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
}

export function relativeLuminance(hex: string): number {
  const { r, g, b } = hexToRgb(hex);
  return (
    0.2126 * srgbToLinear(r) +
    0.7152 * srgbToLinear(g) +
    0.0722 * srgbToLinear(b)
  );
}

export function contrastRatio(hexA: string, hexB: string): number {
  const lumA = relativeLuminance(hexA);
  const lumB = relativeLuminance(hexB);
  const lighter = Math.max(lumA, lumB);
  const darker = Math.min(lumA, lumB);
  return Number(((lighter + 0.05) / (darker + 0.05)).toFixed(2));
}

export function pickContrastingText(bgHex: string): '#FFFFFF' | '#030407' {
  const whiteContrast = contrastRatio(bgHex, '#FFFFFF');
  const midnightContrast = contrastRatio(bgHex, '#030407');
  return whiteContrast >= midnightContrast ? '#FFFFFF' : '#030407';
}

function saturationOf({ r, g, b }: Rgb): number {
  const max = Math.max(r, g, b) / 255;
  const min = Math.min(r, g, b) / 255;
  if (max === min) return 0;
  const l = (max + min) / 2;
  return l > 0.5
    ? (max - min) / (2 - max - min)
    : (max - min) / (max + min);
}

/**
 * Classic deterministic pixel color quantizer (bucketed histogram + vibrance scoring, zero AI).
 * Mirrors material_color_utilities Quantizer + Score on a 64x64 pixel buffer.
 */
export function quantizeRgbaPixels(
  rgba: Uint8ClampedArray | number[],
): PaletteColors {
  const buckets = new Map<
    string,
    { count: number; rSum: number; gSum: number; bSum: number }
  >();

  for (let i = 0; i + 3 < rgba.length; i += 4) {
    const a = rgba[i + 3];
    if (a < 128) continue;
    const r = rgba[i];
    const g = rgba[i + 1];
    const b = rgba[i + 2];
    const qr = r >> 4;
    const qg = g >> 4;
    const qb = b >> 4;
    const key = `${qr}:${qg}:${qb}`;
    const prev = buckets.get(key);
    if (prev) {
      prev.count += 1;
      prev.rSum += r;
      prev.gSum += g;
      prev.bSum += b;
    } else {
      buckets.set(key, { count: 1, rSum: r, gSum: g, bSum: b });
    }
  }

  if (buckets.size === 0) {
    return { dominant: '#1558C9', vibrant: '#1558C9', dark: '#030407' };
  }

  const entries = Array.from(buckets.values()).map((b) => {
    const rgb = {
      r: Math.round(b.rSum / b.count),
      g: Math.round(b.gSum / b.count),
      b: Math.round(b.bSum / b.count),
    };
    const sat = saturationOf(rgb);
    const luma = (0.299 * rgb.r + 0.587 * rgb.g + 0.114 * rgb.b) / 255;
    // Penalize pure black/white for vibrant scoring
    const midLumaWeight = 1 - Math.abs(luma - 0.5) * 1.4;
    const vibrantScore = b.count * (0.2 + sat * 4.5) * Math.max(0.15, midLumaWeight);
    return { rgb, count: b.count, sat, luma, vibrantScore };
  });

  const maxSat = Math.max(...entries.map((e) => e.sat));
  // Fallback person artwork is monochrome -> Midnight Cobalt palette
  if (maxSat < 0.12) {
    return { dominant: '#1558C9', vibrant: '#1558C9', dark: '#030407' };
  }

  entries.sort((a, b) => b.count - a.count);
  const dominant = rgbToHex(entries[0].rgb);

  const byVibrant = [...entries].sort((a, b) => b.vibrantScore - a.vibrantScore);
  const vibrant = rgbToHex(byVibrant[0].rgb);
  const dark = mixColors(vibrant, '#030407', 0.78);

  return { dominant, vibrant, dark };
}
