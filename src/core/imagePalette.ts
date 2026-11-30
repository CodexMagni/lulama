import { quantizeRgbaPixels } from './atmosphere';
import type { PaletteColors } from '../types/lulama';

const paletteCache = new Map<string, PaletteColors>();

export async function extractPaletteFromImageUrl(
  url: string,
  fallback: PaletteColors = { dominant: '#1558C9', vibrant: '#1558C9', dark: '#030407' },
): Promise<PaletteColors> {
  if (!url) return fallback;
  const cached = paletteCache.get(url);
  if (cached) return cached;

  if (typeof document === 'undefined') return fallback;

  return new Promise((resolve) => {
    const img = new Image();
    img.crossOrigin = 'anonymous';
    img.onload = () => {
      try {
        const canvas = document.createElement('canvas');
        canvas.width = 64;
        canvas.height = 64;
        const ctx = canvas.getContext('2d');
        if (!ctx) {
          resolve(fallback);
          return;
        }
        ctx.drawImage(img, 0, 0, 64, 64);
        const data = ctx.getImageData(0, 0, 64, 64).data;
        const palette = quantizeRgbaPixels(data);
        paletteCache.set(url, palette);
        resolve(palette);
      } catch {
        resolve(fallback);
      }
    };
    img.onerror = () => resolve(fallback);
    img.src = url;
  });
}
