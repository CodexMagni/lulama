import type { SkinConfig } from '../types/lulama';

export const SKIN_PRESETS: SkinConfig[] = [
  {
    id: 'violet-peach',
    name: 'Violet + Peach',
    tone: '#120A19',
    glow: '#7E649E',
    accent: '#FFBE98',
    player: 'vinylArc',
    buttons: 'glass',
    nav: 'iconsOnly',
    homeCard: 'artFilledFrame',
    atmosphereIntensity: 0.78,
    cornerScale: 1.05,
  },
  {
    id: 'peach-fuzz',
    name: 'Peach Fuzz',
    tone: '#1A0E16',
    glow: '#ED8663',
    accent: '#FFF4ED',
    player: 'cinematic',
    buttons: 'glass',
    nav: 'iconsOnly',
    homeCard: 'artFilledFrame',
    atmosphereIntensity: 0.82,
    cornerScale: 1.1,
  },
  {
    id: 'orchid-velvet',
    name: 'Orchid Velvet',
    tone: '#160B21',
    glow: '#9A6BC2',
    accent: '#F5A482',
    player: 'vinylArc',
    buttons: 'glass',
    nav: 'glassPill',
    homeCard: 'artFilledFrame',
    atmosphereIntensity: 0.8,
    cornerScale: 1.05,
  },
  {
    id: 'dusk-canyon',
    name: 'Dusk Canyon',
    tone: '#1D1014',
    glow: '#C96356',
    accent: '#FFBE98',
    player: 'capsule',
    buttons: 'solid',
    nav: 'iconsOnly',
    homeCard: 'glassCard',
    atmosphereIntensity: 0.76,
    cornerScale: 1.15,
  },
  {
    id: 'midnight-cobalt',
    name: 'Midnight Cobalt',
    tone: '#070912',
    glow: '#1558C9',
    accent: '#D4FF24',
    player: 'vinylArc',
    buttons: 'glass',
    nav: 'glassPill',
    homeCard: 'artFilledFrame',
    atmosphereIntensity: 0.75,
    cornerScale: 1,
  },
];

export const TONE_SWATCHES = [
  '#120A19',
  '#1B1026',
  '#241428',
  '#2A171C',
  '#1E1420',
  '#070912',
];

function toBase64Utf8(str: string): string {
  if (typeof Buffer !== 'undefined') {
    return Buffer.from(str, 'utf8').toString('base64');
  }
  const bytes = new TextEncoder().encode(str);
  let bin = '';
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin);
}

function fromBase64Utf8(b64: string): string {
  if (typeof Buffer !== 'undefined') {
    return Buffer.from(b64, 'base64').toString('utf8');
  }
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return new TextDecoder().decode(bytes);
}

export function encodeSkinCode(skin: SkinConfig): string {
  const payload = {
    v: 1,
    n: skin.name,
    t: skin.tone,
    g: skin.glow,
    a: skin.accent,
    p: skin.player,
    b: skin.buttons,
    nv: skin.nav,
    hc: skin.homeCard,
    ai: skin.atmosphereIntensity,
    cs: skin.cornerScale,
  };
  return `LULAMA1:${toBase64Utf8(JSON.stringify(payload))}`;
}

export function decodeSkinCode(code: string): SkinConfig | null {
  try {
    const trimmed = code.trim();
    const rawB64 = trimmed.startsWith('LULAMA1:')
      ? trimmed.slice('LULAMA1:'.length)
      : trimmed;
    const json = JSON.parse(fromBase64Utf8(rawB64));
    if (!json || typeof json !== 'object') return null;
    if (typeof json.t !== 'string' || typeof json.g !== 'string' || typeof json.a !== 'string') {
      return null;
    }
    const validPlayer = ['vinylArc', 'cinematic', 'capsule'].includes(json.p)
      ? json.p
      : 'vinylArc';
    const validButtons = ['glass', 'solid'].includes(json.b) ? json.b : 'glass';
    const validNav = ['glassPill', 'iconsOnly'].includes(json.nv) ? json.nv : 'glassPill';
    const validHomeCard = ['artFilledFrame', 'glassCard'].includes(json.hc)
      ? json.hc
      : 'artFilledFrame';

    return {
      id: `custom-${Date.now()}`,
      name: typeof json.n === 'string' && json.n.trim() ? json.n.trim().slice(0, 24) : 'Shared Skin',
      tone: json.t,
      glow: json.g,
      accent: json.a,
      player: validPlayer,
      buttons: validButtons,
      nav: validNav,
      homeCard: validHomeCard,
      atmosphereIntensity:
        typeof json.ai === 'number' ? Math.max(0, Math.min(1, json.ai)) : 0.75,
      cornerScale:
        typeof json.cs === 'number' ? Math.max(0.6, Math.min(1.4, json.cs)) : 1,
    };
  } catch {
    return null;
  }
}
