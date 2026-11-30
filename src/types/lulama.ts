export type NowPlayingStyle = 'vinylArc' | 'cinematic' | 'capsule';
export type ButtonStyleKind = 'glass' | 'solid';
export type NavStyle = 'glassPill' | 'iconsOnly';
export type HomeCardStyle = 'artFilledFrame' | 'glassCard';
export type RepeatMode = 'off' | 'all' | 'one';
export type CutoutType = 'dynamic-island' | 'punch-hole' | 'classic-notch' | 'none';

export type ScreenId =
  | 'splash'
  | 'onboarding'
  | 'home'
  | 'library'
  | 'search'
  | 'playlists'
  | 'album'
  | 'artist'
  | 'nowPlaying'
  | 'lyrics'
  | 'queue'
  | 'equaliser'
  | 'sleepTimer'
  | 'voice'
  | 'settings'
  | 'identityStudio'
  | 'designStudio'
  | 'lockMode'
  | 'landscape';

export interface PaletteColors {
  dominant: string;
  vibrant: string;
  dark: string;
}

export interface LyricLine {
  timeSec: number;
  text: string;
}

export interface Track {
  id: string;
  title: string;
  artist: string;
  album: string;
  year?: number;
  genre: string;
  durationSec: number;
  trackNumber: number;
  format: 'MP3' | 'FLAC' | 'WAV' | 'AAC' | 'OGG';
  bitDepth?: string;
  artworkUrl: string; // '/assets/brand/default_artwork.jpg' or data URL / blob URL
  isFallbackArt?: boolean;
  palette: PaletteColors;
  playCount: number;
  lastPlayedAt?: number;
  addedAt: number;
  liked: boolean;
  lrcSource?: string;
  lyrics: LyricLine[];
  audioUrl?: string; // Object URL backed by File/Blob from device storage or IndexedDB
  fileKey?: string; // Deduplication fingerprint: name::size::lastModified
}

export interface Playlist {
  id: string;
  name: string;
  trackIds: string[];
  liked?: boolean;
  createdAt: number;
}

export interface SkinConfig {
  id: string;
  name: string;
  tone: string; // Background base (#030407)
  glow: string; // Atmosphere glow (#1558C9)
  accent: string; // Action lime (#D4FF24)
  player: NowPlayingStyle;
  buttons: ButtonStyleKind;
  nav: NavStyle;
  homeCard: HomeCardStyle;
  atmosphereIntensity: number; // 0..1
  cornerScale: number; // 0.6..1.4
}

export type AppIconOption = 'person' | 'black' | 'white' | 'cobalt' | 'lime';

export interface IdentityConfig {
  appName: string; // 1..15 chars
  greetingName: string;
  appIcon: AppIconOption;
  pageImageUrl: string;
  pageImageDim: number; // 0..0.9
}

export interface EqPreset {
  id: string;
  name: string;
  bassDb: number; // 0..12
  bands: [number, number, number, number, number]; // 60, 230, 910, 3.6k, 14k in -12..+12 dB
}

export interface QuoteItem {
  id: string;
  text: string;
  pinned?: boolean;
  custom?: boolean;
  lastShownAt?: number;
}

export interface AppSettings {
  colourFromArtwork: boolean;
  tintWholeApp: boolean;
  notchMusicPill: boolean;
  cutoutType: CutoutType;
  holdSeekStepSec: 5 | 10 | 15;
  gapless: boolean;
  crossfadeSec: number; // 0..12
  resumeOnHeadphones: boolean;
  keepScreenOnLockMode: boolean;
  autoLockOnCharge: boolean;
  minSongLengthSec: number;
  lastScanAt: number;
}
