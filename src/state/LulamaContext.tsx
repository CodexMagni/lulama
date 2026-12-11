import React, {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useRef,
  useState,
} from 'react';
import { audioEngine } from '../audio/audioEngine';
import { mixColors } from '../core/atmosphere';
import {
  buildFileFingerprint,
  detectAudioFormat,
  extractFileTags,
  inferFromFilename,
  measureAudioDuration,
} from '../core/audioTags';
import { DEFAULT_PERSON_ART } from '../core/brand';
import { DISCOVERY_ROTATE_SEC, pickNextDiscovery } from '../core/discovery';
import { extractPaletteFromImageUrl } from '../core/imagePalette';
import {
  clearStoredTracks,
  deleteStoredTrack,
  loadAllStoredTracks,
  loadMusicFolderHandle,
  loadStoredPlaylists,
  saveMusicFolderHandle,
  saveStoredPlaylists,
  saveStoredTracks,
  type StoredTrackRecord,
  updateStoredTrackMeta,
} from '../core/localLibraryDb';
import { parseLrc } from '../core/lrcParser';
import {
  clearUpNext,
  enqueueEnd,
  enqueueNext,
  moveQueueItem,
  removeAtQueueIndex,
  shuffleKeepingCurrent,
} from '../core/queueLogic';
import { SKIN_PRESETS } from '../core/skinCodec';
import { computeFadeVolume, type SleepTimerState } from '../core/sleepTimer';
import { parseVoiceCommand } from '../core/voiceParser';
import { EQ_PRESETS } from '../data/eqPresets';
import { BUNDLED_QUOTES, pickQuoteForSession } from '../data/motivationQuotes';
import type {
  AppSettings,
  IdentityConfig,
  LyricLine,
  Playlist,
  QuoteItem,
  RepeatMode,
  ScreenId,
  SkinConfig,
  Track,
} from '../types/lulama';

const STORAGE_KEY = 'lulama_state_v3';

export interface VoiceHistoryItem {
  id: string;
  transcript: string;
  result: string;
  ok: boolean;
  timestamp: number;
}

interface PersistedSlice {
  onboarded: boolean;
  identity: IdentityConfig;
  skin: SkinConfig;
  savedSkins: SkinConfig[];
  settings: AppSettings;
  eqEnabled: boolean;
  eqPresetId: string;
  bassDb: number;
  eqBands: [number, number, number, number, number];
  recentSearches: string[];
  customQuotes: QuoteItem[];
  lastTrackId: string;
  lastPositionSec: number;
  realSecondsPlayed: number;
}

const DEFAULT_IDENTITY: IdentityConfig = {
  appName: 'LULAMA',
  greetingName: '',
  appIcon: 'person',
  pageImageUrl: DEFAULT_PERSON_ART,
  pageImageDim: 0.48,
};

const DEFAULT_SETTINGS: AppSettings = {
  colourFromArtwork: true,
  tintWholeApp: true,
  notchMusicPill: true,
  cutoutType: 'dynamic-island',
  holdSeekStepSec: 5,
  gapless: true,
  crossfadeSec: 3,
  resumeOnHeadphones: true,
  keepScreenOnLockMode: true,
  autoLockOnCharge: false,
  minSongLengthSec: 10,
  lastScanAt: 0,
};

function loadPersisted(): Partial<PersistedSlice> {
  try {
    const rawV3 = localStorage.getItem(STORAGE_KEY);
    if (rawV3) return JSON.parse(rawV3) as Partial<PersistedSlice>;

    const rawV2 = localStorage.getItem('lulama_state_v2');
    if (!rawV2) return {};
    const parsedV2 = JSON.parse(rawV2) as Partial<PersistedSlice>;
    // Upgrade legacy default skin to the new Violet + Peach signature theme
    const upgradedSkin =
      !parsedV2.skin || parsedV2.skin.id === 'midnight-cobalt'
        ? SKIN_PRESETS[0]
        : parsedV2.skin;
    return {
      ...parsedV2,
      skin: upgradedSkin,
      savedSkins: SKIN_PRESETS,
    };
  } catch {
    return {};
  }
}

async function collectFilesFromDirectoryHandle(
  dirHandle: FileSystemDirectoryHandle,
  prefix = '',
): Promise<File[]> {
  const collected: File[] = [];
  const entries = (
    dirHandle as unknown as {
      values: () => AsyncIterable<FileSystemHandle>;
    }
  ).values();

  for await (const entry of entries) {
    if (entry.kind === 'file') {
      try {
        const file = await (entry as FileSystemFileHandle).getFile();
        if (prefix) {
          Object.defineProperty(file, 'webkitRelativePath', {
            value: `${prefix}/${file.name}`,
            configurable: true,
          });
        }
        collected.push(file);
      } catch {
        // Ignore unreadable file entries
      }
    } else if (entry.kind === 'directory') {
      const subPrefix = prefix ? `${prefix}/${entry.name}` : entry.name;
      const subFiles = await collectFilesFromDirectoryHandle(
        entry as FileSystemDirectoryHandle,
        subPrefix,
      );
      collected.push(...subFiles);
    }
  }
  return collected;
}

export interface LulamaContextValue {
  // Navigation
  screen: ScreenId;
  previousScreen: ScreenId;
  navigate: (to: ScreenId, opts?: { album?: string; artist?: string }) => void;
  goBack: () => void;
  selectedAlbumName: string;
  selectedArtistName: string;

  // Library & Playlists (Real Device Files Only)
  tracks: Track[];
  playlists: Playlist[];
  isHydrating: boolean;
  isImporting: boolean;
  hasFolderPermission: boolean;
  importAudioFiles: (files: FileList | File[]) => Promise<number>;
  pickMusicFolder: () => Promise<'ok' | 'cancelled' | 'unsupported'>;
  rescanLibrary: () => Promise<number>;
  removeTrack: (trackId: string) => Promise<void>;
  clearLibrary: () => Promise<void>;
  toggleLikeTrack: (trackId: string) => void;
  updateTrackTags: (
    trackId: string,
    patch: Partial<Pick<Track, 'title' | 'artist' | 'album' | 'genre' | 'artworkUrl'>>,
    artworkBlob?: Blob,
  ) => void;
  updateTrackLyrics: (trackId: string, lyrics: LyricLine[], sourceName?: string) => void;
  createPlaylist: (name: string, trackIds?: string[]) => Playlist;
  deletePlaylist: (id: string) => void;
  renamePlaylist: (id: string, name: string) => void;
  addTrackToPlaylist: (playlistId: string, trackId: string) => void;
  removeTrackFromPlaylist: (playlistId: string, trackId: string) => void;

  // Playback & Queue
  queueIds: string[];
  currentQueueIndex: number;
  currentTrack: Track | null;
  upNextTracks: Track[];
  isPlaying: boolean;
  positionSec: number;
  volume: number; // 0..100
  muted: boolean;
  shuffle: boolean;
  repeatMode: RepeatMode;
  playTrack: (trackId: string, newQueueIds?: string[]) => void;
  togglePlayPause: () => void;
  stopPlayback: () => void;
  nextTrack: () => void;
  prevTrack: () => void;
  seekTo: (sec: number) => void;
  seekBy: (deltaSec: number) => void;
  setVolumePercent: (pct: number) => void;
  toggleMute: () => void;
  toggleShuffle: () => void;
  cycleRepeat: () => void;
  setRepeatMode: (mode: RepeatMode) => void;
  playNextInQueue: (trackId: string) => void;
  addToQueue: (trackId: string) => void;
  removeQueueItem: (queueIdx: number) => void;
  reorderQueueItem: (fromIdx: number, toIdx: number) => void;
  clearQueueAfterCurrent: () => void;
  saveQueueAsPlaylist: (name: string) => void;

  // Discovery & Quotes
  discovery: ReturnType<typeof pickNextDiscovery>;
  discoveryCountdownSec: number;
  skipDiscoveryPick: () => void;
  activeQuote: QuoteItem;
  refreshQuote: () => void;
  addCustomQuote: (text: string) => void;
  pinQuote: (id: string) => void;

  // Equalizer & Bass
  eqEnabled: boolean;
  setEqEnabled: (on: boolean) => void;
  eqPresetId: string;
  bassDb: number;
  eqBands: [number, number, number, number, number];
  applyEqPreset: (presetId: string) => void;
  setBassDb: (db: number) => void;
  setEqBand: (index: number, db: number) => void;

  // Sleep Timer
  sleepTimer: SleepTimerState;
  startSleepTimer: (mode: 'minutes' | 'end-of-song', minutes?: number) => void;
  cancelSleepTimer: () => void;
  setSleepFade: (fade: boolean) => void;

  // Voice
  voiceHistory: VoiceHistoryItem[];
  executeVoiceTranscript: (
    transcript: string,
  ) => { ok: boolean; feedback: string };

  // Personalization & Settings
  onboarded: boolean;
  completeOnboarding: () => void;
  identity: IdentityConfig;
  setIdentity: (next: IdentityConfig) => void;
  resetIdentity: () => void;
  skin: SkinConfig;
  savedSkins: SkinConfig[];
  setSkin: (next: SkinConfig) => void;
  saveCurrentSkinAs: (name: string) => void;
  settings: AppSettings;
  updateSettings: (patch: Partial<AppSettings>) => void;

  // Atmosphere computed colors
  atmosphereGlow: string;
  atmosphereCardAccent: string;

  // Search
  recentSearches: string[];
  addRecentSearch: (q: string) => void;

  // Backup Export / Import
  exportBackupJson: () => string;
  importBackupJson: (jsonStr: string) => boolean;

  // Real listening stats
  minutesThisMonth: number;
  toastMessage: string | null;
  showToast: (msg: string) => void;
}

const LulamaContext = createContext<LulamaContextValue | null>(null);

export const LulamaProvider: React.FC<{ children: React.ReactNode }> = ({
  children,
}) => {
  const persisted = useMemo(() => loadPersisted(), []);

  const hasAutostart =
    typeof window !== 'undefined' &&
    new URLSearchParams(window.location.search).get('autostart') === '1';

  const [onboarded, setOnboarded] = useState<boolean>(
    hasAutostart || Boolean(persisted.onboarded),
  );
  const [screen, setScreen] = useState<ScreenId>(
    hasAutostart ? 'home' : 'splash',
  );
  const [historyStack, setHistoryStack] = useState<ScreenId[]>(['home']);
  const [selectedAlbumName, setSelectedAlbumName] = useState<string>('');
  const [selectedArtistName, setSelectedArtistName] = useState<string>('');

  // Zero mock tracks & zero mock playlists — strictly device/phone files!
  const [tracks, setTracks] = useState<Track[]>([]);
  const [playlists, setPlaylists] = useState<Playlist[]>([]);
  const [isHydrating, setIsHydrating] = useState<boolean>(true);
  const [isImporting, setIsImporting] = useState<boolean>(false);
  const [hasFolderPermission, setHasFolderPermission] = useState<boolean>(false);

  const [queueIds, setQueueIds] = useState<string[]>([]);
  const [currentQueueIndex, setCurrentQueueIndex] = useState<number>(0);
  const [isPlaying, setIsPlaying] = useState<boolean>(false);
  const [positionSec, setPositionSec] = useState<number>(0);
  const [realSecondsPlayed, setRealSecondsPlayed] = useState<number>(
    persisted.realSecondsPlayed ?? 0,
  );
  const [volume, setVolume] = useState<number>(82);
  const [muted, setMuted] = useState<boolean>(false);
  const [shuffle, setShuffle] = useState<boolean>(false);
  const [repeatMode, setRepeatMode] = useState<RepeatMode>('off');

  const [identity, setIdentityState] = useState<IdentityConfig>(
    persisted.identity ?? DEFAULT_IDENTITY,
  );
  const [skin, setSkinState] = useState<SkinConfig>(
    persisted.skin ?? SKIN_PRESETS[0],
  );
  const [savedSkins, setSavedSkins] = useState<SkinConfig[]>(
    persisted.savedSkins ?? SKIN_PRESETS,
  );
  const [settings, setSettingsState] = useState<AppSettings>(
    persisted.settings ?? DEFAULT_SETTINGS,
  );

  // Equalizer
  const [eqEnabled, setEqEnabledState] = useState<boolean>(
    persisted.eqEnabled ?? true,
  );
  const [eqPresetId, setEqPresetId] = useState<string>(
    persisted.eqPresetId ?? 'bass-boost',
  );
  const [bassDb, setBassDbState] = useState<number>(persisted.bassDb ?? 9);
  const [eqBands, setEqBands] = useState<[number, number, number, number, number]>(
    persisted.eqBands ?? [9, 5, 0, 0, 1],
  );

  // Sleep Timer
  const [sleepTimer, setSleepTimer] = useState<SleepTimerState>({
    active: false,
    mode: 'minutes',
    selectedMinutes: 30,
    remainingSec: 30 * 60,
    totalSec: 30 * 60,
    fadeLast10Sec: true,
  });

  // Voice history starts genuinely empty
  const [voiceHistory, setVoiceHistory] = useState<VoiceHistoryItem[]>([]);

  // Quotes & Discovery
  const [quotes, setQuotes] = useState<QuoteItem[]>(() => [
    ...BUNDLED_QUOTES,
    ...(persisted.customQuotes ?? []),
  ]);
  const [activeQuote, setActiveQuote] = useState<QuoteItem>(() =>
    pickQuoteForSession(BUNDLED_QUOTES),
  );
  const [recentDiscoveryIds, setRecentDiscoveryIds] = useState<string[]>([]);
  const [lastDiscoveryKind, setLastDiscoveryKind] = useState<'song' | 'album'>('album');
  const [discoveryLabelIdx, setDiscoveryLabelIdx] = useState<number>(0);
  const [discoveryCountdownSec, setDiscoveryCountdownSec] = useState<number>(
    DISCOVERY_ROTATE_SEC,
  );
  const [discovery, setDiscovery] = useState(() =>
    pickNextDiscovery({
      tracks: [],
      recentPickIds: [],
      lastKind: 'album',
      labelIndex: 0,
    }),
  );

  // Recent searches start genuinely empty
  const [recentSearches, setRecentSearches] = useState<string[]>(
    persisted.recentSearches ?? [],
  );
  const [toastMessage, setToastMessage] = useState<string | null>(null);
  const toastTimerRef = useRef<number | null>(null);
  const playlistsHydratedRef = useRef<boolean>(false);

  const showToast = useCallback((msg: string) => {
    setToastMessage(msg);
    if (toastTimerRef.current) window.clearTimeout(toastTimerRef.current);
    toastTimerRef.current = window.setTimeout(() => setToastMessage(null), 2400);
  }, []);

  // Hydrate persisted real phone tracks & playlists from IndexedDB on boot
  useEffect(() => {
    let cancelled = false;
    (async () => {
      const [storedTracks, storedPlaylists, folderHandle] = await Promise.all([
        loadAllStoredTracks(),
        loadStoredPlaylists(),
        loadMusicFolderHandle(),
      ]);
      if (cancelled) return;

      if (folderHandle) setHasFolderPermission(true);

      const hydratedTracks: Track[] = storedTracks
        .sort((a, b) => b.addedAt - a.addedAt)
        .map((rec) => {
          const audioUrl = URL.createObjectURL(rec.audioBlob);
          const artworkUrl = rec.artworkBlob
            ? URL.createObjectURL(rec.artworkBlob)
            : DEFAULT_PERSON_ART;
          return {
            id: rec.id,
            fileKey: rec.fileKey,
            title: rec.title,
            artist: rec.artist,
            album: rec.album,
            year: rec.year,
            genre: rec.genre,
            durationSec: rec.durationSec,
            trackNumber: rec.trackNumber,
            format: rec.format,
            bitDepth: rec.bitDepth,
            artworkUrl,
            isFallbackArt: rec.isFallbackArt ?? !rec.artworkBlob,
            palette: rec.palette,
            playCount: rec.playCount,
            lastPlayedAt: rec.lastPlayedAt,
            addedAt: rec.addedAt,
            liked: rec.liked,
            lrcSource: rec.lrcSource,
            lyrics: rec.lyrics,
            audioUrl,
          };
        });

      setTracks(hydratedTracks);
      setPlaylists(storedPlaylists);
      playlistsHydratedRef.current = true;

      if (hydratedTracks.length > 0) {
        const lastIdx = hydratedTracks.findIndex((t) => t.id === persisted.lastTrackId);
        const leadIdx = lastIdx >= 0 ? lastIdx : 0;
        const orderedIds = [
          hydratedTracks[leadIdx].id,
          ...hydratedTracks
            .filter((_, idx) => idx !== leadIdx)
            .map((t) => t.id),
        ];
        setQueueIds(orderedIds);
        setCurrentQueueIndex(0);
        if (lastIdx >= 0 && persisted.lastPositionSec) {
          setPositionSec(persisted.lastPositionSec);
        }
      }
      setIsHydrating(false);
    })();
    return () => {
      cancelled = true;
    };
  }, [persisted.lastTrackId, persisted.lastPositionSec]);

  // Persist playlists to IndexedDB whenever edited after hydration
  useEffect(() => {
    if (!playlistsHydratedRef.current) return;
    void saveStoredPlaylists(playlists);
  }, [playlists]);

  // Keep discovery synced when library changes (empty -> populated)
  useEffect(() => {
    if (tracks.length === 0) {
      setDiscovery(
        pickNextDiscovery({
          tracks: [],
          recentPickIds: [],
          lastKind: 'album',
          labelIndex: 0,
        }),
      );
      return;
    }
    setDiscovery((prev) => {
      if (prev.track && tracks.some((t) => t.id === prev.track!.id)) {
        return prev;
      }
      return pickNextDiscovery({
        tracks,
        recentPickIds: recentDiscoveryIds,
        lastKind: lastDiscoveryKind,
        labelIndex: discoveryLabelIdx,
      });
    });
  }, [tracks, recentDiscoveryIds, lastDiscoveryKind, discoveryLabelIdx]);

  // Splash auto-advance <= 600ms
  useEffect(() => {
    if (screen !== 'splash') return;
    const timer = window.setTimeout(() => {
      setScreen(onboarded ? 'home' : 'onboarding');
    }, 560);
    return () => window.clearTimeout(timer);
  }, [screen, onboarded]);

  const currentTrack = useMemo(() => {
    if (tracks.length === 0) return null;
    const id = queueIds[currentQueueIndex];
    return tracks.find((t) => t.id === id) ?? tracks[0] ?? null;
  }, [queueIds, currentQueueIndex, tracks]);

  const upNextTracks = useMemo(() => {
    const ids = queueIds.slice(currentQueueIndex + 1);
    return ids
      .map((id) => tracks.find((t) => t.id === id))
      .filter((t): t is Track => Boolean(t));
  }, [queueIds, currentQueueIndex, tracks]);

  // Track real listening seconds while audio plays
  useEffect(() => {
    if (!isPlaying || !currentTrack) return;
    const id = window.setInterval(() => {
      setRealSecondsPlayed((prev) => prev + 1);
    }, 1000);
    return () => window.clearInterval(id);
  }, [isPlaying, currentTrack]);

  // Persist non-binary preferences & stats
  useEffect(() => {
    try {
      const payload: PersistedSlice = {
        onboarded,
        identity,
        skin,
        savedSkins,
        settings,
        eqEnabled,
        eqPresetId,
        bassDb,
        eqBands,
        recentSearches,
        customQuotes: quotes.filter((q) => q.custom || q.pinned),
        lastTrackId: currentTrack?.id ?? '',
        lastPositionSec: Math.floor(positionSec),
        realSecondsPlayed,
      };
      localStorage.setItem(STORAGE_KEY, JSON.stringify(payload));
    } catch {
      // Ignore storage quota errors
    }
  }, [
    onboarded,
    identity,
    skin,
    savedSkins,
    settings,
    eqEnabled,
    eqPresetId,
    bassDb,
    eqBands,
    recentSearches,
    quotes,
    currentTrack?.id,
    Math.floor(positionSec / 5),
    Math.floor(realSecondsPlayed / 10),
  ]);

  // Sync audio EQ & volume
  useEffect(() => {
    audioEngine.setEq(eqEnabled, bassDb, eqBands);
  }, [eqEnabled, bassDb, eqBands]);

  useEffect(() => {
    const baseVol = volume / 100;
    const effective = sleepTimer.active
      ? computeFadeVolume(sleepTimer.remainingSec, sleepTimer.fadeLast10Sec, baseVol)
      : baseVol;
    audioEngine.setVolume(effective, muted);
  }, [volume, muted, sleepTimer]);

  // Sync CSS variables for dynamic skin tokens
  useEffect(() => {
    const root = document.documentElement;
    root.style.setProperty('--lulama-tone', skin.tone);
    root.style.setProperty('--lulama-glow', skin.glow);
    root.style.setProperty('--lulama-accent', skin.accent);
    root.style.setProperty('--lulama-corner-scale', String(skin.cornerScale));
  }, [skin]);

  // Navigation
  const navigate = useCallback(
    (to: ScreenId, opts?: { album?: string; artist?: string }) => {
      if (opts?.album) setSelectedAlbumName(opts.album);
      if (opts?.artist) setSelectedArtistName(opts.artist);
      setHistoryStack((prev) => (prev[prev.length - 1] === to ? prev : [...prev, to]));
      setScreen(to);
    },
    [],
  );

  const goBack = useCallback(() => {
    setHistoryStack((prev) => {
      if (prev.length <= 1) {
        setScreen('home');
        return ['home'];
      }
      const next = prev.slice(0, -1);
      setScreen(next[next.length - 1]);
      return next;
    });
  }, []);

  const previousScreen = historyStack[Math.max(0, historyStack.length - 2)] ?? 'home';

  // Playback actions
  const markTrackPlayed = useCallback((trackId: string) => {
    const now = Date.now();
    setTracks((prev) =>
      prev.map((t) =>
        t.id === trackId ? { ...t, playCount: t.playCount + 1, lastPlayedAt: now } : t,
      ),
    );
    void updateStoredTrackMeta(trackId, { lastPlayedAt: now });
  }, []);

  const updateKnownDuration = useCallback((trackId: string, sec: number) => {
    if (!Number.isFinite(sec) || sec <= 0) return;
    setTracks((prev) =>
      prev.map((t) => (t.id === trackId && t.durationSec !== sec ? { ...t, durationSec: sec } : t)),
    );
    void updateStoredTrackMeta(trackId, { durationSec: sec });
  }, []);

  const nextTrackRef = useRef<() => void>(() => {});

  const startTrackInEngine = useCallback(
    (target: Track, posSec: number) => {
      audioEngine.startTrack(
        target,
        posSec,
        (sec) => setPositionSec(sec),
        () => nextTrackRef.current(),
        (dur) => updateKnownDuration(target.id, dur),
      );
    },
    [updateKnownDuration],
  );

  const playTrack = useCallback(
    (trackId: string, newQueueIds?: string[]) => {
      const target = tracks.find((t) => t.id === trackId);
      if (!target) return;
      let nextQueue = newQueueIds && newQueueIds.length > 0 ? newQueueIds : queueIds;
      let idx = nextQueue.indexOf(trackId);
      if (idx === -1) {
        nextQueue = [trackId, ...nextQueue];
        idx = 0;
      }
      setQueueIds(nextQueue);
      setCurrentQueueIndex(idx);
      setPositionSec(0);
      setIsPlaying(true);
      markTrackPlayed(trackId);
      void updateStoredTrackMeta(trackId, {
        playCount: target.playCount + 1,
        lastPlayedAt: Date.now(),
      });
      startTrackInEngine(target, 0);
    },
    [tracks, queueIds, markTrackPlayed, startTrackInEngine],
  );

  const nextTrack = useCallback(() => {
    if (queueIds.length === 0) return;
    if (repeatMode === 'one' && currentTrack) {
      setPositionSec(0);
      setIsPlaying(true);
      startTrackInEngine(currentTrack, 0);
      return;
    }
    let nextIdx = currentQueueIndex + 1;
    if (nextIdx >= queueIds.length) {
      if (repeatMode === 'all') {
        nextIdx = 0;
      } else {
        setIsPlaying(false);
        audioEngine.pause();
        return;
      }
    }
    const nextId = queueIds[nextIdx];
    const target = tracks.find((t) => t.id === nextId);
    if (!target) return;
    setCurrentQueueIndex(nextIdx);
    setPositionSec(0);
    setIsPlaying(true);
    markTrackPlayed(target.id);
    void updateStoredTrackMeta(target.id, {
      playCount: target.playCount + 1,
      lastPlayedAt: Date.now(),
    });
    startTrackInEngine(target, 0);

    if (sleepTimer.active && sleepTimer.mode === 'end-of-song') {
      setSleepTimer((s) => ({ ...s, active: false }));
      setIsPlaying(false);
      audioEngine.pause();
      showToast('Sleep timer ended');
    }
  }, [
    queueIds,
    currentQueueIndex,
    repeatMode,
    currentTrack,
    tracks,
    markTrackPlayed,
    startTrackInEngine,
    sleepTimer.active,
    sleepTimer.mode,
    showToast,
  ]);

  useEffect(() => {
    nextTrackRef.current = nextTrack;
  }, [nextTrack]);

  const prevTrack = useCallback(() => {
    if (!currentTrack) return;
    if (positionSec > 4) {
      setPositionSec(0);
      audioEngine.seek(0);
      return;
    }
    const prevIdx =
      currentQueueIndex > 0
        ? currentQueueIndex - 1
        : repeatMode === 'all'
          ? queueIds.length - 1
          : 0;
    const prevId = queueIds[prevIdx];
    const target = tracks.find((t) => t.id === prevId);
    if (!target) return;
    setCurrentQueueIndex(prevIdx);
    setPositionSec(0);
    setIsPlaying(true);
    startTrackInEngine(target, 0);
  }, [currentTrack, positionSec, currentQueueIndex, repeatMode, queueIds, tracks, startTrackInEngine]);

  const togglePlayPause = useCallback(() => {
    if (!currentTrack) return;
    if (isPlaying) {
      setIsPlaying(false);
      audioEngine.pause();
    } else {
      setIsPlaying(true);
      audioEngine.resume(
        currentTrack,
        positionSec,
        (sec) => setPositionSec(sec),
        () => nextTrackRef.current(),
        (dur) => updateKnownDuration(currentTrack.id, dur),
      );
      if (currentTrack.playCount === 0) {
        markTrackPlayed(currentTrack.id);
        void updateStoredTrackMeta(currentTrack.id, {
          playCount: 1,
          lastPlayedAt: Date.now(),
        });
      }
    }
  }, [currentTrack, isPlaying, positionSec, markTrackPlayed, updateKnownDuration]);

  const stopPlayback = useCallback(() => {
    setIsPlaying(false);
    setPositionSec(0);
    audioEngine.pause();
    showToast('Playback stopped');
  }, [showToast]);

  const seekTo = useCallback(
    (sec: number) => {
      if (!currentTrack) return;
      const maxSec = Math.max(0, currentTrack.durationSec - 1);
      const clamped = Math.max(0, Math.min(maxSec, Math.round(sec)));
      setPositionSec(clamped);
      audioEngine.seek(clamped);
    },
    [currentTrack],
  );

  const seekBy = useCallback(
    (deltaSec: number) => {
      seekTo(positionSec + deltaSec);
    },
    [positionSec, seekTo],
  );

  // Discovery Box 3-minute countdown (only ticks when library has songs)
  const skipDiscoveryPick = useCallback(() => {
    if (tracks.length === 0) return;
    const next = pickNextDiscovery({
      tracks,
      recentPickIds: recentDiscoveryIds,
      lastKind: lastDiscoveryKind,
      labelIndex: discoveryLabelIdx + 1,
    });
    setDiscovery(next);
    setRecentDiscoveryIds(next.recentPickIds);
    setLastDiscoveryKind(next.kind);
    setDiscoveryLabelIdx((i) => i + 1);
    setDiscoveryCountdownSec(DISCOVERY_ROTATE_SEC);
  }, [tracks, recentDiscoveryIds, lastDiscoveryKind, discoveryLabelIdx]);

  useEffect(() => {
    if (tracks.length === 0) return;
    const timer = window.setInterval(() => {
      setDiscoveryCountdownSec((prev) => {
        if (prev <= 1) {
          skipDiscoveryPick();
          return DISCOVERY_ROTATE_SEC;
        }
        return prev - 1;
      });
    }, 1000);
    return () => window.clearInterval(timer);
  }, [tracks.length, skipDiscoveryPick]);

  // Sleep timer countdown
  useEffect(() => {
    if (!sleepTimer.active || sleepTimer.mode !== 'minutes') return;
    const timer = window.setInterval(() => {
      setSleepTimer((prev) => {
        if (!prev.active) return prev;
        if (prev.remainingSec <= 1) {
          setIsPlaying(false);
          audioEngine.pause();
          return { ...prev, active: false, remainingSec: 0 };
        }
        return { ...prev, remainingSec: prev.remainingSec - 1 };
      });
    }, 1000);
    return () => window.clearInterval(timer);
  }, [sleepTimer.active, sleepTimer.mode]);

  // Controls
  const setVolumePercent = useCallback((pct: number) => {
    const clamped = Math.max(0, Math.min(100, Math.round(pct)));
    setVolume(clamped);
    if (clamped > 0) setMuted(false);
  }, []);

  const toggleMute = useCallback(() => setMuted((m) => !m), []);

  const toggleShuffle = useCallback(() => {
    setShuffle((prev) => {
      const next = !prev;
      if (next && queueIds.length > 1) {
        const res = shuffleKeepingCurrent(queueIds, currentQueueIndex);
        setQueueIds(res.queueIds);
        setCurrentQueueIndex(res.currentIndex);
      }
      return next;
    });
  }, [queueIds, currentQueueIndex]);

  const cycleRepeat = useCallback(() => {
    setRepeatMode((prev) =>
      prev === 'off' ? 'all' : prev === 'all' ? 'one' : 'off',
    );
  }, []);

  // Queue operations
  const playNextInQueue = useCallback(
    (trackId: string) => {
      setQueueIds((prev) => enqueueNext(prev, currentQueueIndex, trackId));
      showToast('Added to Play next');
    },
    [currentQueueIndex, showToast],
  );

  const addToQueue = useCallback(
    (trackId: string) => {
      setQueueIds((prev) => enqueueEnd(prev, trackId));
      showToast('Added to queue');
    },
    [showToast],
  );

  const removeQueueItem = useCallback(
    (queueIdx: number) => {
      const res = removeAtQueueIndex(queueIds, currentQueueIndex, queueIdx);
      setQueueIds(res.queueIds);
      setCurrentQueueIndex(res.currentIndex);
    },
    [queueIds, currentQueueIndex],
  );

  const reorderQueueItem = useCallback(
    (fromIdx: number, toIdx: number) => {
      const res = moveQueueItem(queueIds, currentQueueIndex, fromIdx, toIdx);
      setQueueIds(res.queueIds);
      setCurrentQueueIndex(res.currentIndex);
    },
    [queueIds, currentQueueIndex],
  );

  const clearQueueAfterCurrent = useCallback(() => {
    const res = clearUpNext(queueIds, currentQueueIndex);
    setQueueIds(res.queueIds);
    setCurrentQueueIndex(res.currentIndex);
    showToast('Queue cleared');
  }, [queueIds, currentQueueIndex, showToast]);

  const createPlaylist = useCallback(
    (name: string, trackIds: string[] = []): Playlist => {
      const clean = name.trim() || 'Untitled Playlist';
      const pl: Playlist = {
        id: `pl-${Date.now()}`,
        name: clean,
        trackIds,
        createdAt: Date.now(),
      };
      setPlaylists((prev) => [pl, ...prev]);
      return pl;
    },
    [],
  );

  const saveQueueAsPlaylist = useCallback(
    (name: string) => {
      createPlaylist(name, queueIds);
      showToast(`Saved "${name}"`);
    },
    [createPlaylist, queueIds, showToast],
  );

  // Import real audio + sidecar .lrc files from phone/device storage
  const importAudioFiles = useCallback(
    async (files: FileList | File[]): Promise<number> => {
      const list = Array.from(files);
      if (list.length === 0) return 0;

      setIsImporting(true);
      try {
        // Build sidecar .lrc map keyed by lowercase base filename
        const lrcMap = new Map<string, { text: string; name: string }>();
        for (const f of list) {
          if (f.name.toLowerCase().endsWith('.lrc')) {
            const base = f.name.replace(/\.lrc$/i, '').toLowerCase();
            try {
              const text = await f.text();
              lrcMap.set(base, { text, name: f.name });
            } catch {
              // Ignore unreadable lrc
            }
          }
        }

        const existingKeys = new Set(tracks.map((t) => t.fileKey).filter(Boolean));
        const defaultPalette = await extractPaletteFromImageUrl(DEFAULT_PERSON_ART);

        const importedTracks: Track[] = [];
        const recordsToStore: StoredTrackRecord[] = [];
        let skippedShort = 0;

        for (const f of list) {
          const format = detectAudioFormat(f.name);
          if (!format) continue;

          const fileKey = buildFileFingerprint(f);
          if (existingKeys.has(fileKey)) continue;
          existingKeys.add(fileKey);

          const audioUrl = URL.createObjectURL(f);
          const [tags, measuredDuration] = await Promise.all([
            extractFileTags(f),
            measureAudioDuration(audioUrl),
          ]);

          // Skip short notification/ringtone clips only when multi-file/folder scanning
          if (
            list.length > 1 &&
            measuredDuration > 0 &&
            measuredDuration < settings.minSongLengthSec
          ) {
            URL.revokeObjectURL(audioUrl);
            skippedShort += 1;
            continue;
          }

          const relPath = (f as File & { webkitRelativePath?: string }).webkitRelativePath;
          const inferred = inferFromFilename(f.name, relPath);
          const baseName = f.name.replace(/\.[^.]+$/, '').toLowerCase();
          const sidecar = lrcMap.get(baseName);
          const parsedSidecar = sidecar ? parseLrc(sidecar.text) : [];
          const lyrics =
            parsedSidecar.length > 0 ? parsedSidecar : tags.lyrics ?? [];

          let artworkBlob: Blob | null = null;
          let artworkUrl = DEFAULT_PERSON_ART;
          let isFallbackArt = true;
          let palette = defaultPalette;

          if (tags.artworkBytes && tags.artworkBytes.length > 0) {
            const copy = new Uint8Array(tags.artworkBytes.length);
            copy.set(tags.artworkBytes);
            artworkBlob = new Blob([copy.buffer], {
              type: tags.artworkMime || 'image/jpeg',
            });
            artworkUrl = URL.createObjectURL(artworkBlob);
            isFallbackArt = false;
            palette = await extractPaletteFromImageUrl(artworkUrl);
          }

          const id = `trk-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`;
          const track: Track = {
            id,
            fileKey,
            title: tags.title || inferred.title,
            artist: tags.artist || inferred.artist,
            album: tags.album || inferred.album,
            year: tags.year,
            genre: tags.genre || 'Music',
            durationSec: measuredDuration > 0 ? measuredDuration : 180,
            trackNumber: tags.trackNumber ?? inferred.trackNumber,
            format,
            bitDepth: tags.bitDepth,
            artworkUrl,
            isFallbackArt,
            palette,
            playCount: 0,
            addedAt: Date.now(),
            liked: false,
            lrcSource: sidecar?.name,
            lyrics,
            audioUrl,
          };

          importedTracks.push(track);
          recordsToStore.push({
            id,
            fileKey,
            title: track.title,
            artist: track.artist,
            album: track.album,
            year: track.year,
            genre: track.genre,
            durationSec: track.durationSec,
            trackNumber: track.trackNumber,
            format: track.format,
            bitDepth: track.bitDepth,
            isFallbackArt: track.isFallbackArt,
            palette: track.palette,
            playCount: 0,
            addedAt: track.addedAt,
            liked: false,
            lrcSource: track.lrcSource,
            lyrics: track.lyrics,
            audioBlob: f,
            artworkBlob,
          });
        }

        // Apply matching .lrc files to already-imported tracks if user imported .lrc separately
        if (lrcMap.size > 0 && importedTracks.length === 0) {
          let matchedLrc = 0;
          setTracks((prev) =>
            prev.map((t) => {
              const hit = lrcMap.get(t.title.toLowerCase());
              if (!hit) return t;
              const parsed = parseLrc(hit.text);
              if (parsed.length === 0) return t;
              matchedLrc += 1;
              void updateStoredTrackMeta(t.id, { lyrics: parsed, lrcSource: hit.name });
              return { ...t, lyrics: parsed, lrcSource: hit.name };
            }),
          );
          if (matchedLrc > 0) {
            showToast(`Synced lyrics for ${matchedLrc} song${matchedLrc > 1 ? 's' : ''}`);
          }
        }

        if (importedTracks.length > 0) {
          await saveStoredTracks(recordsToStore);
          setTracks((prev) => [...importedTracks, ...prev]);
          setQueueIds((prev) => {
            const newIds = importedTracks.map((t) => t.id);
            return prev.length === 0 ? newIds : [...prev, ...newIds];
          });
          setSettingsState((s) => ({ ...s, lastScanAt: Date.now() }));
          const skipNote = skippedShort > 0 ? ` (${skippedShort} short clips skipped)` : '';
          showToast(
            `Added ${importedTracks.length} song${importedTracks.length > 1 ? 's' : ''} from device${skipNote}`,
          );
        } else if (lrcMap.size === 0) {
          showToast('No new audio files found');
        }
        return importedTracks.length;
      } finally {
        setIsImporting(false);
      }
    },
    [tracks, settings.minSongLengthSec, showToast],
  );

  const pickMusicFolder = useCallback(async (): Promise<
    'ok' | 'cancelled' | 'unsupported'
  > => {
    const win = window as unknown as {
      showDirectoryPicker?: (opts?: { mode?: 'read' }) => Promise<FileSystemDirectoryHandle>;
    };
    if (typeof win.showDirectoryPicker !== 'function') {
      return 'unsupported';
    }
    try {
      const dirHandle = await win.showDirectoryPicker({ mode: 'read' });
      await saveMusicFolderHandle(dirHandle);
      setHasFolderPermission(true);
      const files = await collectFilesFromDirectoryHandle(dirHandle);
      await importAudioFiles(files);
      return 'ok';
    } catch {
      return 'cancelled';
    }
  }, [importAudioFiles]);

  const rescanLibrary = useCallback(async (): Promise<number> => {
    const folderHandle = await loadMusicFolderHandle();
    if (folderHandle) {
      try {
        const permHandle = folderHandle as unknown as {
          queryPermission?: (opts: { mode: 'read' }) => Promise<string>;
          requestPermission?: (opts: { mode: 'read' }) => Promise<string>;
        };
        let state = permHandle.queryPermission
          ? await permHandle.queryPermission({ mode: 'read' })
          : 'granted';
        if (state !== 'granted' && permHandle.requestPermission) {
          state = await permHandle.requestPermission({ mode: 'read' });
        }
        if (state === 'granted') {
          const files = await collectFilesFromDirectoryHandle(folderHandle);
          const added = await importAudioFiles(files);
          setSettingsState((s) => ({ ...s, lastScanAt: Date.now() }));
          if (added === 0) {
            showToast(`Folder up to date · ${tracks.length} songs`);
          }
          return tracks.length + added;
        }
      } catch {
        // Fall through to status toast
      }
    }
    setSettingsState((s) => ({ ...s, lastScanAt: Date.now() }));
    showToast(
      tracks.length > 0
        ? `Library checked · ${tracks.length} songs ready`
        : 'Select songs or a Music folder from your phone',
    );
    return tracks.length;
  }, [importAudioFiles, tracks.length, showToast]);

  const removeTrack = useCallback(
    async (trackId: string) => {
      if (currentTrack?.id === trackId) {
        audioEngine.pause();
        setIsPlaying(false);
        setPositionSec(0);
      }
      setTracks((prev) => prev.filter((t) => t.id !== trackId));
      setQueueIds((prev) => prev.filter((id) => id !== trackId));
      setPlaylists((prev) =>
        prev.map((p) => ({ ...p, trackIds: p.trackIds.filter((id) => id !== trackId) })),
      );
      await deleteStoredTrack(trackId);
      showToast('Song removed');
    },
    [currentTrack?.id, showToast],
  );

  const clearLibrary = useCallback(async () => {
    audioEngine.pause();
    setIsPlaying(false);
    setPositionSec(0);
    setTracks([]);
    setQueueIds([]);
    setCurrentQueueIndex(0);
    await clearStoredTracks();
    showToast('Library cleared');
  }, [showToast]);

  const toggleLikeTrack = useCallback((trackId: string) => {
    setTracks((prev) =>
      prev.map((t) => {
        if (t.id !== trackId) return t;
        const nextLiked = !t.liked;
        void updateStoredTrackMeta(trackId, { liked: nextLiked });
        return { ...t, liked: nextLiked };
      }),
    );
  }, []);

  const updateTrackTags = useCallback(
    (
      trackId: string,
      patch: Partial<Pick<Track, 'title' | 'artist' | 'album' | 'genre' | 'artworkUrl'>>,
      artworkBlob?: Blob,
    ) => {
      setTracks((prev) =>
        prev.map((t) => (t.id === trackId ? { ...t, ...patch } : t)),
      );
      void updateStoredTrackMeta(trackId, {
        title: patch.title,
        artist: patch.artist,
        album: patch.album,
        genre: patch.genre,
        ...(artworkBlob ? { artworkBlob, isFallbackArt: false } : {}),
      });
      if (patch.artworkUrl) {
        void extractPaletteFromImageUrl(patch.artworkUrl).then((palette) => {
          setTracks((prev) =>
            prev.map((t) => (t.id === trackId ? { ...t, palette, isFallbackArt: false } : t)),
          );
          void updateStoredTrackMeta(trackId, { palette, isFallbackArt: false });
        });
      }
      showToast('Tags updated');
    },
    [showToast],
  );

  const updateTrackLyrics = useCallback(
    (trackId: string, lyrics: LyricLine[], sourceName?: string) => {
      setTracks((prev) =>
        prev.map((t) => {
          if (t.id !== trackId) return t;
          const src = sourceName ?? t.lrcSource ?? `${t.title}.lrc`;
          void updateStoredTrackMeta(trackId, { lyrics, lrcSource: src });
          return { ...t, lyrics, lrcSource: src };
        }),
      );
      showToast('Lyrics saved');
    },
    [showToast],
  );

  const deletePlaylist = useCallback((id: string) => {
    setPlaylists((prev) => prev.filter((p) => p.id !== id));
  }, []);

  const renamePlaylist = useCallback((id: string, name: string) => {
    setPlaylists((prev) =>
      prev.map((p) => (p.id === id ? { ...p, name: name.trim() || p.name } : p)),
    );
  }, []);

  const addTrackToPlaylist = useCallback(
    (playlistId: string, trackId: string) => {
      setPlaylists((prev) =>
        prev.map((p) =>
          p.id === playlistId && !p.trackIds.includes(trackId)
            ? { ...p, trackIds: [...p.trackIds, trackId] }
            : p,
        ),
      );
      showToast('Added to playlist');
    },
    [showToast],
  );

  const removeTrackFromPlaylist = useCallback((playlistId: string, trackId: string) => {
    setPlaylists((prev) =>
      prev.map((p) =>
        p.id === playlistId
          ? { ...p, trackIds: p.trackIds.filter((id) => id !== trackId) }
          : p,
      ),
    );
  }, []);

  // Quotes
  const refreshQuote = useCallback(() => {
    setActiveQuote(pickQuoteForSession(quotes));
  }, [quotes]);

  const addCustomQuote = useCallback((text: string) => {
    const clean = text.trim();
    if (!clean) return;
    const item: QuoteItem = { id: `qc-${Date.now()}`, text: clean, custom: true, pinned: true };
    setQuotes((prev) => [item, ...prev.map((q) => ({ ...q, pinned: false }))]);
    setActiveQuote(item);
  }, []);

  const pinQuote = useCallback((id: string) => {
    setQuotes((prev) => prev.map((q) => ({ ...q, pinned: q.id === id })));
  }, []);

  // Equalizer
  const applyEqPreset = useCallback((presetId: string) => {
    const preset = EQ_PRESETS.find((p) => p.id === presetId);
    if (!preset) return;
    setEqPresetId(preset.id);
    setBassDbState(preset.bassDb);
    setEqBands([...preset.bands] as [number, number, number, number, number]);
  }, []);

  const setBassDb = useCallback((db: number) => {
    const clamped = Math.max(0, Math.min(12, Math.round(db)));
    setBassDbState(clamped);
    setEqPresetId('custom');
    setEqBands((prev) => [clamped, Math.round(clamped * 0.55), prev[2], prev[3], prev[4]]);
  }, []);

  const setEqBand = useCallback((index: number, db: number) => {
    const clamped = Math.max(-12, Math.min(12, Math.round(db)));
    setEqPresetId('custom');
    setEqBands((prev) => {
      const next = [...prev] as [number, number, number, number, number];
      next[index] = clamped;
      return next;
    });
    if (index === 0) setBassDbState(Math.max(0, clamped));
  }, []);

  // Sleep timer
  const startSleepTimer = useCallback(
    (mode: 'minutes' | 'end-of-song', minutes = 30) => {
      setSleepTimer((prev) => ({
        ...prev,
        active: true,
        mode,
        selectedMinutes: minutes,
        totalSec: minutes * 60,
        remainingSec: minutes * 60,
      }));
      showToast(
        mode === 'end-of-song' ? 'Stops at end of song' : `Sleep timer: ${minutes} min`,
      );
    },
    [showToast],
  );

  const cancelSleepTimer = useCallback(() => {
    setSleepTimer((prev) => ({ ...prev, active: false }));
    showToast('Sleep timer cancelled');
  }, [showToast]);

  const setSleepFade = useCallback((fade: boolean) => {
    setSleepTimer((prev) => ({ ...prev, fadeLast10Sec: fade }));
  }, []);

  // Voice execution
  const executeVoiceTranscript = useCallback(
    (transcript: string): { ok: boolean; feedback: string } => {
      const parsed = parseVoiceCommand(transcript, { tracks, playlists });
      const entry: VoiceHistoryItem = {
        id: `vh-${Date.now()}`,
        transcript,
        result: parsed.feedback,
        ok: parsed.matched,
        timestamp: Date.now(),
      };
      setVoiceHistory((prev) => [entry, ...prev].slice(0, 10));

      if (!parsed.matched) {
        return { ok: false, feedback: parsed.feedback };
      }

      switch (parsed.type) {
        case 'transport':
          if (parsed.action === 'play') {
            if (!isPlaying) togglePlayPause();
          } else if (parsed.action === 'pause') {
            if (isPlaying) togglePlayPause();
          } else {
            stopPlayback();
          }
          break;
        case 'track':
          if (parsed.action === 'next') nextTrack();
          else prevTrack();
          break;
        case 'volume':
          if (parsed.muted !== undefined) setMuted(parsed.muted);
          else if (parsed.level !== undefined) setVolumePercent(parsed.level);
          else if (parsed.delta !== undefined) setVolumePercent(volume + parsed.delta);
          break;
        case 'shuffle':
          if (shuffle !== parsed.enabled) toggleShuffle();
          break;
        case 'repeat':
          setRepeatMode(parsed.mode);
          break;
        case 'seek':
          seekBy(parsed.deltaSec);
          break;
        case 'playMatch':
          if (parsed.kind === 'playlist') {
            const pl = playlists.find((p) => p.id === parsed.id);
            if (pl && pl.trackIds.length > 0) playTrack(pl.trackIds[0], pl.trackIds);
          } else {
            playTrack(parsed.id);
          }
          break;
        case 'like':
          if (currentTrack && !currentTrack.liked) toggleLikeTrack(currentTrack.id);
          break;
        case 'sleep':
          startSleepTimer('minutes', parsed.minutes);
          break;
        case 'bass':
          setBassDb(bassDb + parsed.deltaDb);
          break;
      }

      return { ok: true, feedback: parsed.feedback };
    },
    [
      tracks,
      playlists,
      isPlaying,
      togglePlayPause,
      stopPlayback,
      nextTrack,
      prevTrack,
      setVolumePercent,
      volume,
      shuffle,
      toggleShuffle,
      seekBy,
      playTrack,
      currentTrack,
      toggleLikeTrack,
      startSleepTimer,
      setBassDb,
      bassDb,
    ],
  );

  // Identity & Skin
  const setIdentity = useCallback(
    (next: IdentityConfig) => {
      setIdentityState(next);
      showToast('Saved');
    },
    [showToast],
  );

  const resetIdentity = useCallback(() => {
    setIdentityState(DEFAULT_IDENTITY);
    showToast('Identity reset');
  }, [showToast]);

  const setSkin = useCallback((next: SkinConfig) => {
    setSkinState(next);
  }, []);

  const saveCurrentSkinAs = useCallback(
    (name: string) => {
      const clean = name.trim() || 'Custom Skin';
      const created: SkinConfig = {
        ...skin,
        id: `custom-${Date.now()}`,
        name: clean,
      };
      setSkinState(created);
      setSavedSkins((prev) => [created, ...prev.filter((s) => s.id !== created.id)]);
      showToast(`Saved "${clean}"`);
    },
    [skin, showToast],
  );

  const updateSettings = useCallback((patch: Partial<AppSettings>) => {
    setSettingsState((prev) => ({ ...prev, ...patch }));
  }, []);

  const addRecentSearch = useCallback((q: string) => {
    const clean = q.trim();
    if (!clean) return;
    setRecentSearches((prev) =>
      [clean, ...prev.filter((x) => x.toLowerCase() !== clean.toLowerCase())].slice(0, 8),
    );
  }, []);

  const exportBackupJson = useCallback(() => {
    return JSON.stringify(
      {
        version: 2,
        exportedAt: new Date().toISOString(),
        identity,
        skin,
        settings,
        playlists,
        likedTrackIds: tracks.filter((t) => t.liked).map((t) => t.id),
      },
      null,
      2,
    );
  }, [identity, skin, settings, playlists, tracks]);

  const importBackupJson = useCallback(
    (jsonStr: string) => {
      try {
        const parsed = JSON.parse(jsonStr);
        if (parsed.identity) setIdentityState(parsed.identity);
        if (parsed.skin) setSkinState(parsed.skin);
        if (parsed.settings) setSettingsState((s) => ({ ...s, ...parsed.settings }));
        if (Array.isArray(parsed.playlists)) setPlaylists(parsed.playlists);
        if (Array.isArray(parsed.likedTrackIds)) {
          const likedSet = new Set<string>(parsed.likedTrackIds);
          setTracks((prev) => prev.map((t) => ({ ...t, liked: likedSet.has(t.id) })));
        }
        showToast('Backup restored');
        return true;
      } catch {
        return false;
      }
    },
    [showToast],
  );

  // Atmosphere computed colors
  const atmosphereGlow = useMemo(() => {
    if (!settings.colourFromArtwork || !currentTrack) return skin.glow;
    return mixColors(skin.glow, currentTrack.palette.vibrant, skin.atmosphereIntensity);
  }, [settings.colourFromArtwork, currentTrack, skin.glow, skin.atmosphereIntensity]);

  const atmosphereCardAccent = useMemo(() => {
    return currentTrack?.palette.vibrant ?? skin.glow;
  }, [currentTrack, skin.glow]);

  const minutesThisMonth = useMemo(() => {
    return Math.round(realSecondsPlayed / 60);
  }, [realSecondsPlayed]);

  const value: LulamaContextValue = {
    screen,
    previousScreen,
    navigate,
    goBack,
    selectedAlbumName,
    selectedArtistName,
    tracks,
    playlists,
    isHydrating,
    isImporting,
    hasFolderPermission,
    importAudioFiles,
    pickMusicFolder,
    rescanLibrary,
    removeTrack,
    clearLibrary,
    toggleLikeTrack,
    updateTrackTags,
    updateTrackLyrics,
    createPlaylist,
    deletePlaylist,
    renamePlaylist,
    addTrackToPlaylist,
    removeTrackFromPlaylist,
    queueIds,
    currentQueueIndex,
    currentTrack,
    upNextTracks,
    isPlaying,
    positionSec,
    volume,
    muted,
    shuffle,
    repeatMode,
    playTrack,
    togglePlayPause,
    stopPlayback,
    nextTrack,
    prevTrack,
    seekTo,
    seekBy,
    setVolumePercent,
    toggleMute,
    toggleShuffle,
    cycleRepeat,
    setRepeatMode,
    playNextInQueue,
    addToQueue,
    removeQueueItem,
    reorderQueueItem,
    clearQueueAfterCurrent,
    saveQueueAsPlaylist,
    discovery,
    discoveryCountdownSec,
    skipDiscoveryPick,
    activeQuote,
    refreshQuote,
    addCustomQuote,
    pinQuote,
    eqEnabled,
    setEqEnabled: setEqEnabledState,
    eqPresetId,
    bassDb,
    eqBands,
    applyEqPreset,
    setBassDb,
    setEqBand,
    sleepTimer,
    startSleepTimer,
    cancelSleepTimer,
    setSleepFade,
    voiceHistory,
    executeVoiceTranscript,
    onboarded,
    completeOnboarding: () => {
      setOnboarded(true);
      navigate('home');
    },
    identity,
    setIdentity,
    resetIdentity,
    skin,
    savedSkins,
    setSkin,
    saveCurrentSkinAs,
    settings,
    updateSettings,
    atmosphereGlow,
    atmosphereCardAccent,
    recentSearches,
    addRecentSearch,
    exportBackupJson,
    importBackupJson,
    minutesThisMonth,
    toastMessage,
    showToast,
  };

  return <LulamaContext.Provider value={value}>{children}</LulamaContext.Provider>;
};

export function useLulama(): LulamaContextValue {
  const ctx = useContext(LulamaContext);
  if (!ctx) throw new Error('useLulama must be used within LulamaProvider');
  return ctx;
}
