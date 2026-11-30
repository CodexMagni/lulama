import type { LyricLine, PaletteColors, Playlist, Track } from '../types/lulama';

const DB_NAME = 'lulama_phone_library_v1';
const DB_VERSION = 1;
const TRACKS_STORE = 'tracks';
const PLAYLISTS_STORE = 'playlists';
const HANDLES_STORE = 'handles';

export interface StoredTrackRecord {
  id: string;
  fileKey?: string;
  title: string;
  artist: string;
  album: string;
  year?: number;
  genre: string;
  durationSec: number;
  trackNumber: number;
  format: Track['format'];
  bitDepth?: string;
  isFallbackArt?: boolean;
  palette: PaletteColors;
  playCount: number;
  lastPlayedAt?: number;
  addedAt: number;
  liked: boolean;
  lrcSource?: string;
  lyrics: LyricLine[];
  audioBlob: Blob;
  artworkBlob?: Blob | null;
}

function openLibraryDb(): Promise<IDBDatabase | null> {
  if (typeof indexedDB === 'undefined') return Promise.resolve(null);
  return new Promise((resolve) => {
    try {
      const req = indexedDB.open(DB_NAME, DB_VERSION);
      req.onupgradeneeded = () => {
        const db = req.result;
        if (!db.objectStoreNames.contains(TRACKS_STORE)) {
          db.createObjectStore(TRACKS_STORE, { keyPath: 'id' });
        }
        if (!db.objectStoreNames.contains(PLAYLISTS_STORE)) {
          db.createObjectStore(PLAYLISTS_STORE, { keyPath: 'id' });
        }
        if (!db.objectStoreNames.contains(HANDLES_STORE)) {
          db.createObjectStore(HANDLES_STORE, { keyPath: 'id' });
        }
      };
      req.onsuccess = () => resolve(req.result);
      req.onerror = () => resolve(null);
    } catch {
      resolve(null);
    }
  });
}

export async function loadAllStoredTracks(): Promise<StoredTrackRecord[]> {
  const db = await openLibraryDb();
  if (!db) return [];
  return new Promise((resolve) => {
    try {
      const tx = db.transaction(TRACKS_STORE, 'readonly');
      const req = tx.objectStore(TRACKS_STORE).getAll();
      req.onsuccess = () => resolve((req.result as StoredTrackRecord[]) ?? []);
      req.onerror = () => resolve([]);
    } catch {
      resolve([]);
    }
  });
}

export async function saveStoredTracks(records: StoredTrackRecord[]): Promise<void> {
  if (records.length === 0) return;
  const db = await openLibraryDb();
  if (!db) return;
  return new Promise((resolve) => {
    try {
      const tx = db.transaction(TRACKS_STORE, 'readwrite');
      const store = tx.objectStore(TRACKS_STORE);
      for (const rec of records) {
        store.put(rec);
      }
      tx.oncomplete = () => resolve();
      tx.onerror = () => resolve();
    } catch {
      resolve();
    }
  });
}

export async function updateStoredTrackMeta(
  trackId: string,
  patch: Partial<Omit<StoredTrackRecord, 'id' | 'audioBlob'>>,
): Promise<void> {
  const db = await openLibraryDb();
  if (!db) return;
  return new Promise((resolve) => {
    try {
      const tx = db.transaction(TRACKS_STORE, 'readwrite');
      const store = tx.objectStore(TRACKS_STORE);
      const getReq = store.get(trackId);
      getReq.onsuccess = () => {
        const existing = getReq.result as StoredTrackRecord | undefined;
        if (existing) {
          store.put({ ...existing, ...patch });
        }
      };
      tx.oncomplete = () => resolve();
      tx.onerror = () => resolve();
    } catch {
      resolve();
    }
  });
}

export async function deleteStoredTrack(trackId: string): Promise<void> {
  const db = await openLibraryDb();
  if (!db) return;
  return new Promise((resolve) => {
    try {
      const tx = db.transaction(TRACKS_STORE, 'readwrite');
      tx.objectStore(TRACKS_STORE).delete(trackId);
      tx.oncomplete = () => resolve();
      tx.onerror = () => resolve();
    } catch {
      resolve();
    }
  });
}

export async function clearStoredTracks(): Promise<void> {
  const db = await openLibraryDb();
  if (!db) return;
  return new Promise((resolve) => {
    try {
      const tx = db.transaction(TRACKS_STORE, 'readwrite');
      tx.objectStore(TRACKS_STORE).clear();
      tx.oncomplete = () => resolve();
      tx.onerror = () => resolve();
    } catch {
      resolve();
    }
  });
}

export async function loadStoredPlaylists(): Promise<Playlist[]> {
  const db = await openLibraryDb();
  if (!db) return [];
  return new Promise((resolve) => {
    try {
      const tx = db.transaction(PLAYLISTS_STORE, 'readonly');
      const req = tx.objectStore(PLAYLISTS_STORE).getAll();
      req.onsuccess = () => resolve((req.result as Playlist[]) ?? []);
      req.onerror = () => resolve([]);
    } catch {
      resolve([]);
    }
  });
}

export async function saveStoredPlaylists(playlists: Playlist[]): Promise<void> {
  const db = await openLibraryDb();
  if (!db) return;
  return new Promise((resolve) => {
    try {
      const tx = db.transaction(PLAYLISTS_STORE, 'readwrite');
      const store = tx.objectStore(PLAYLISTS_STORE);
      store.clear();
      for (const pl of playlists) {
        store.put(pl);
      }
      tx.oncomplete = () => resolve();
      tx.onerror = () => resolve();
    } catch {
      resolve();
    }
  });
}

export async function saveMusicFolderHandle(handle: FileSystemDirectoryHandle): Promise<void> {
  const db = await openLibraryDb();
  if (!db) return;
  return new Promise((resolve) => {
    try {
      const tx = db.transaction(HANDLES_STORE, 'readwrite');
      tx.objectStore(HANDLES_STORE).put({ id: 'music-root', handle });
      tx.oncomplete = () => resolve();
      tx.onerror = () => resolve();
    } catch {
      resolve();
    }
  });
}

export async function loadMusicFolderHandle(): Promise<FileSystemDirectoryHandle | null> {
  const db = await openLibraryDb();
  if (!db) return null;
  return new Promise((resolve) => {
    try {
      const tx = db.transaction(HANDLES_STORE, 'readonly');
      const req = tx.objectStore(HANDLES_STORE).get('music-root');
      req.onsuccess = () =>
        resolve((req.result as { handle?: FileSystemDirectoryHandle } | undefined)?.handle ?? null);
      req.onerror = () => resolve(null);
    } catch {
      resolve(null);
    }
  });
}
