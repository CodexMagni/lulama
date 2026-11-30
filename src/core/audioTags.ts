import { parseLrc } from './lrcParser';
import type { LyricLine, Track } from '../types/lulama';

export interface ParsedAudioTags {
  title?: string;
  artist?: string;
  album?: string;
  genre?: string;
  year?: number;
  trackNumber?: number;
  lyrics?: LyricLine[];
  artworkBytes?: Uint8Array;
  artworkMime?: string;
  bitDepth?: string;
}

const VALID_FORMATS = new Set(['MP3', 'FLAC', 'WAV', 'AAC', 'M4A', 'OGG', 'OPUS']);

export function detectAudioFormat(filename: string): Track['format'] | null {
  const ext = filename.split('.').pop()?.toUpperCase();
  if (!ext || !VALID_FORMATS.has(ext)) return null;
  if (ext === 'M4A') return 'AAC';
  if (ext === 'OPUS') return 'OGG';
  return ext as Track['format'];
}

export function buildFileFingerprint(file: {
  name: string;
  size: number;
  lastModified?: number;
  webkitRelativePath?: string;
}): string {
  const rel = file.webkitRelativePath && file.webkitRelativePath.length > 0 ? file.webkitRelativePath : file.name;
  return `${rel}::${file.size}::${file.lastModified ?? 0}`;
}

export function inferFromFilename(
  filename: string,
  relativePath?: string,
): { title: string; artist: string; album: string; trackNumber: number } {
  const base = filename.replace(/\.[^.]+$/, '').trim();
  let trackNumber = 1;
  let cleaned = base;

  const numPrefix = cleaned.match(/^(\d{1,2})\s*[-._)]\s*(.+)$/);
  if (numPrefix) {
    trackNumber = Math.max(1, parseInt(numPrefix[1], 10));
    cleaned = numPrefix[2].trim();
  }

  let artist = 'Unknown artist';
  let title = cleaned || 'Untitled';
  const dashSplit = cleaned.split(/\s+-\s+/);
  if (dashSplit.length >= 2) {
    artist = dashSplit[0].trim() || 'Unknown artist';
    title = dashSplit.slice(1).join(' - ').trim() || title;
  }

  let album = 'Phone Music';
  if (relativePath) {
    const parts = relativePath.split('/').filter(Boolean);
    if (parts.length >= 2) {
      album = parts[parts.length - 2] || 'Phone Music';
    }
  }

  return { title, artist, album, trackNumber };
}

function decodeTextBytes(bytes: Uint8Array, encodingByte?: number): string {
  if (bytes.length === 0) return '';
  let enc = 'utf-8';
  let slice = bytes;

  if (encodingByte !== undefined) {
    if (encodingByte === 0) {
      enc = 'iso-8859-1';
    } else if (encodingByte === 1) {
      // UTF-16 with BOM
      if (bytes.length >= 2 && bytes[0] === 0xff && bytes[1] === 0xfe) {
        enc = 'utf-16le';
        slice = bytes.slice(2);
      } else if (bytes.length >= 2 && bytes[0] === 0xfe && bytes[1] === 0xff) {
        enc = 'utf-16be';
        slice = bytes.slice(2);
      } else {
        enc = 'utf-16le';
      }
    } else if (encodingByte === 2) {
      enc = 'utf-16be';
    } else {
      enc = 'utf-8';
    }
  }

  try {
    const decoded = new TextDecoder(enc).decode(slice);
    return decoded.replace(/\0+$/g, '').replace(/\0/g, ' ').trim();
  } catch {
    let out = '';
    for (let i = 0; i < slice.length; i++) {
      if (slice[i] >= 32) out += String.fromCharCode(slice[i]);
    }
    return out.trim();
  }
}

function readSynchsafeInt(b: Uint8Array, offset: number): number {
  return (
    ((b[offset] & 0x7f) << 21) |
    ((b[offset + 1] & 0x7f) << 14) |
    ((b[offset + 2] & 0x7f) << 7) |
    (b[offset + 3] & 0x7f)
  );
}

function readUint32BE(b: Uint8Array, offset: number): number {
  return (
    ((b[offset] << 24) |
      (b[offset + 1] << 16) |
      (b[offset + 2] << 8) |
      b[offset + 3]) >>>
    0
  );
}

function readUint24BE(b: Uint8Array, offset: number): number {
  return ((b[offset] << 16) | (b[offset + 1] << 8) | b[offset + 2]) >>> 0;
}

function removeId3Unsync(data: Uint8Array): Uint8Array {
  const out: number[] = [];
  for (let i = 0; i < data.length; i++) {
    out.push(data[i]);
    if (data[i] === 0xff && i + 1 < data.length && data[i + 1] === 0x00) {
      i += 1;
    }
  }
  return new Uint8Array(out);
}

function findNullTerminator(data: Uint8Array, start: number, isUtf16: boolean): number {
  if (isUtf16) {
    for (let i = start; i + 1 < data.length; i += 2) {
      if (data[i] === 0 && data[i + 1] === 0) return i;
    }
    return data.length;
  }
  for (let i = start; i < data.length; i++) {
    if (data[i] === 0) return i;
  }
  return data.length;
}

export function parseId3v2(bytes: Uint8Array): ParsedAudioTags {
  const result: ParsedAudioTags = {};
  if (
    bytes.length < 10 ||
    bytes[0] !== 0x49 || // I
    bytes[1] !== 0x44 || // D
    bytes[2] !== 0x33    // 3
  ) {
    return result;
  }

  const version = bytes[3]; // 2, 3, or 4
  const flags = bytes[5];
  const tagSize = readSynchsafeInt(bytes, 6);
  const tagEnd = Math.min(bytes.length, 10 + tagSize);

  let pos = 10;
  // Skip extended header in v2.3 / v2.4
  if ((flags & 0x40) !== 0 && pos + 4 <= tagEnd) {
    const extSize = version === 4 ? readSynchsafeInt(bytes, pos) : readUint32BE(bytes, pos) + 4;
    pos += Math.max(4, extSize);
  }

  const globalUnsync = (flags & 0x80) !== 0;

  while (pos + (version === 2 ? 6 : 10) <= tagEnd) {
    let frameId = '';
    let frameSize = 0;
    let frameFlags = 0;
    let headerLen = 10;

    if (version === 2) {
      headerLen = 6;
      frameId = String.fromCharCode(bytes[pos], bytes[pos + 1], bytes[pos + 2]);
      frameSize = readUint24BE(bytes, pos + 3);
    } else {
      frameId = String.fromCharCode(
        bytes[pos],
        bytes[pos + 1],
        bytes[pos + 2],
        bytes[pos + 3],
      );
      frameSize =
        version === 4
          ? readSynchsafeInt(bytes, pos + 4)
          : readUint32BE(bytes, pos + 4);
      frameFlags = (bytes[pos + 8] << 8) | bytes[pos + 9];
    }

    if (frameId.replace(/\0/g, '').length === 0 || frameSize <= 0) break;
    const dataStart = pos + headerLen;
    const dataEnd = Math.min(tagEnd, dataStart + frameSize);
    pos = dataEnd;

    let payload: Uint8Array = bytes.slice(dataStart, dataEnd);
    const frameUnsync = version === 4 && (frameFlags & 0x02) !== 0;
    if (globalUnsync || frameUnsync) {
      payload = removeId3Unsync(payload);
    }

    if (payload.length === 0) continue;

    if (frameId === 'TIT2' || frameId === 'TT2') {
      const val = decodeTextBytes(payload.slice(1), payload[0]);
      if (val) result.title = val;
    } else if (frameId === 'TPE1' || frameId === 'TP1') {
      const val = decodeTextBytes(payload.slice(1), payload[0]);
      if (val) result.artist = val;
    } else if (frameId === 'TALB' || frameId === 'TAL') {
      const val = decodeTextBytes(payload.slice(1), payload[0]);
      if (val) result.album = val;
    } else if (frameId === 'TCON' || frameId === 'TCO') {
      const val = decodeTextBytes(payload.slice(1), payload[0]).replace(/^\(\d+\)\s*/, '');
      if (val) result.genre = val;
    } else if (frameId === 'TYER' || frameId === 'TDRC' || frameId === 'TYE') {
      const val = decodeTextBytes(payload.slice(1), payload[0]);
      const match = val.match(/\d{4}/);
      if (match) result.year = parseInt(match[0], 10);
    } else if (frameId === 'TRCK' || frameId === 'TRK') {
      const val = decodeTextBytes(payload.slice(1), payload[0]);
      const num = parseInt(val.split('/')[0], 10);
      if (Number.isFinite(num) && num > 0) result.trackNumber = num;
    } else if (frameId === 'USLT' && payload.length > 4 && !result.lyrics) {
      const encByte = payload[0];
      const isUtf16 = encByte === 1 || encByte === 2;
      const descEnd = findNullTerminator(payload, 4, isUtf16);
      const textStart = Math.min(payload.length, descEnd + (isUtf16 ? 2 : 1));
      const text = decodeTextBytes(payload.slice(textStart), encByte);
      if (text) {
        const parsed = parseLrc(text);
        if (parsed.length > 0) {
          result.lyrics = parsed;
        } else {
          result.lyrics = text
            .split(/\r?\n/)
            .map((line, i) => ({ timeSec: i * 5, text: line.trim() }))
            .filter((l) => l.text.length > 0);
        }
      }
    } else if (frameId === 'APIC' && !result.artworkBytes && payload.length > 4) {
      const encByte = payload[0];
      const isUtf16 = encByte === 1 || encByte === 2;
      const mimeEnd = findNullTerminator(payload, 1, false);
      const mime = decodeTextBytes(payload.slice(1, mimeEnd), 0) || 'image/jpeg';
      const picTypeIdx = mimeEnd + 1;
      if (picTypeIdx < payload.length) {
        const descStart = picTypeIdx + 1;
        const descEnd = findNullTerminator(payload, descStart, isUtf16);
        const imgStart = Math.min(payload.length, descEnd + (isUtf16 ? 2 : 1));
        if (imgStart < payload.length) {
          result.artworkBytes = payload.slice(imgStart);
          result.artworkMime = mime.includes('/') ? mime : 'image/jpeg';
        }
      }
    } else if (frameId === 'PIC' && !result.artworkBytes && payload.length > 6) {
      const encByte = payload[0];
      const isUtf16 = encByte === 1 || encByte === 2;
      const fmt = String.fromCharCode(payload[1], payload[2], payload[3]).toUpperCase();
      const mime = fmt === 'PNG' ? 'image/png' : 'image/jpeg';
      const descEnd = findNullTerminator(payload, 5, isUtf16);
      const imgStart = Math.min(payload.length, descEnd + (isUtf16 ? 2 : 1));
      if (imgStart < payload.length) {
        result.artworkBytes = payload.slice(imgStart);
        result.artworkMime = mime;
      }
    }
  }

  return result;
}

export function parseId3v1(tailBytes: Uint8Array): ParsedAudioTags {
  if (tailBytes.length < 128) return {};
  const offset = tailBytes.length - 128;
  if (
    tailBytes[offset] !== 0x54 || // T
    tailBytes[offset + 1] !== 0x41 || // A
    tailBytes[offset + 2] !== 0x47    // G
  ) {
    return {};
  }
  const title = decodeTextBytes(tailBytes.slice(offset + 3, offset + 33), 0);
  const artist = decodeTextBytes(tailBytes.slice(offset + 33, offset + 63), 0);
  const album = decodeTextBytes(tailBytes.slice(offset + 63, offset + 93), 0);
  const yearStr = decodeTextBytes(tailBytes.slice(offset + 93, offset + 97), 0);
  const year = /^\d{4}$/.test(yearStr) ? parseInt(yearStr, 10) : undefined;
  return {
    title: title || undefined,
    artist: artist || undefined,
    album: album || undefined,
    year,
  };
}

function applyVorbisComment(comment: string, out: ParsedAudioTags): void {
  const eqIdx = comment.indexOf('=');
  if (eqIdx <= 0) return;
  const key = comment.slice(0, eqIdx).trim().toUpperCase();
  const val = comment.slice(eqIdx + 1).trim();
  if (!val) return;
  if (key === 'TITLE' && !out.title) out.title = val;
  else if ((key === 'ARTIST' || key === 'ALBUMARTIST') && !out.artist) out.artist = val;
  else if (key === 'ALBUM' && !out.album) out.album = val;
  else if (key === 'GENRE' && !out.genre) out.genre = val;
  else if (key === 'DATE' && !out.year) {
    const m = val.match(/\d{4}/);
    if (m) out.year = parseInt(m[0], 10);
  } else if (key === 'TRACKNUMBER' && !out.trackNumber) {
    const n = parseInt(val.split('/')[0], 10);
    if (Number.isFinite(n) && n > 0) out.trackNumber = n;
  } else if (key === 'LYRICS' && !out.lyrics) {
    const parsed = parseLrc(val);
    if (parsed.length > 0) out.lyrics = parsed;
  }
}

export function parseFlacMetadata(bytes: Uint8Array): ParsedAudioTags {
  const out: ParsedAudioTags = {};
  if (
    bytes.length < 8 ||
    bytes[0] !== 0x66 || // f
    bytes[1] !== 0x4c || // L
    bytes[2] !== 0x61 || // a
    bytes[3] !== 0x43    // C
  ) {
    return out;
  }

  let pos = 4;
  while (pos + 4 <= bytes.length) {
    const header = bytes[pos];
    const isLast = (header & 0x80) !== 0;
    const blockType = header & 0x7f;
    const blockSize = readUint24BE(bytes, pos + 1);
    pos += 4;
    if (pos + blockSize > bytes.length) break;
    const block = bytes.slice(pos, pos + blockSize);
    pos += blockSize;

    if (blockType === 0 && block.length >= 14) {
      // STREAMINFO: bits per sample at byte 12..13
      const bps = (((block[12] & 0x01) << 4) | (block[13] >> 4)) + 1;
      if (bps >= 16) out.bitDepth = `${bps}-bit`;
    } else if (blockType === 4 && block.length >= 8) {
      // VORBIS_COMMENT (little endian lengths)
      const view = new DataView(block.buffer, block.byteOffset, block.byteLength);
      let cPos = 0;
      const vendorLen = view.getUint32(cPos, true);
      cPos += 4 + vendorLen;
      if (cPos + 4 <= block.length) {
        const count = view.getUint32(cPos, true);
        cPos += 4;
        for (let i = 0; i < count && cPos + 4 <= block.length; i++) {
          const len = view.getUint32(cPos, true);
          cPos += 4;
          if (cPos + len > block.length) break;
          const comment = decodeTextBytes(block.slice(cPos, cPos + len), 3);
          applyVorbisComment(comment, out);
          cPos += len;
        }
      }
    } else if (blockType === 6 && !out.artworkBytes && block.length >= 32) {
      // PICTURE block (big endian)
      let pPos = 4; // skip pictureType
      const mimeLen = readUint32BE(block, pPos);
      pPos += 4;
      if (pPos + mimeLen + 4 <= block.length) {
        const mime = decodeTextBytes(block.slice(pPos, pPos + mimeLen), 0) || 'image/jpeg';
        pPos += mimeLen;
        const descLen = readUint32BE(block, pPos);
        pPos += 4 + descLen + 16; // skip description + width/height/depth/colors
        if (pPos + 4 <= block.length) {
          const imgLen = readUint32BE(block, pPos);
          pPos += 4;
          if (imgLen > 0 && pPos + imgLen <= block.length) {
            out.artworkBytes = block.slice(pPos, pPos + imgLen);
            out.artworkMime = mime;
          }
        }
      }
    }

    if (isLast) break;
  }

  return out;
}

export function parseMp4Atoms(bytes: Uint8Array): ParsedAudioTags {
  const out: ParsedAudioTags = {};

  const walk = (start: number, end: number) => {
    let pos = start;
    while (pos + 8 <= end) {
      const size = readUint32BE(bytes, pos);
      if (size < 8 || pos + size > end) break;
      const type = String.fromCharCode(
        bytes[pos + 4],
        bytes[pos + 5],
        bytes[pos + 6],
        bytes[pos + 7],
      );
      const bodyStart = pos + 8;
      const bodyEnd = pos + size;

      if (type === 'moov' || type === 'udta' || type === 'ilst') {
        walk(bodyStart, bodyEnd);
      } else if (type === 'meta') {
        walk(bodyStart + 4, bodyEnd);
      } else if (
        type === '\u00a9nam' ||
        type === '\u00a9ART' ||
        type === '\u00a9alb' ||
        type === '\u00a9gen' ||
        type === '\u00a9day' ||
        type === 'trkn' ||
        type === 'covr'
      ) {
        // Find child 'data' atom inside this ilst item
        let itemPos = bodyStart;
        while (itemPos + 16 <= bodyEnd) {
          const subSize = readUint32BE(bytes, itemPos);
          if (subSize < 16 || itemPos + subSize > bodyEnd) break;
          const subType = String.fromCharCode(
            bytes[itemPos + 4],
            bytes[itemPos + 5],
            bytes[itemPos + 6],
            bytes[itemPos + 7],
          );
          if (subType === 'data') {
            const dataType = readUint32BE(bytes, itemPos + 8);
            const payload = bytes.slice(itemPos + 16, itemPos + subSize);
            if (type === '\u00a9nam') out.title = decodeTextBytes(payload, 3);
            else if (type === '\u00a9ART') out.artist = decodeTextBytes(payload, 3);
            else if (type === '\u00a9alb') out.album = decodeTextBytes(payload, 3);
            else if (type === '\u00a9gen') out.genre = decodeTextBytes(payload, 3);
            else if (type === '\u00a9day') {
              const m = decodeTextBytes(payload, 3).match(/\d{4}/);
              if (m) out.year = parseInt(m[0], 10);
            } else if (type === 'trkn' && payload.length >= 4) {
              const n = (payload[2] << 8) | payload[3];
              if (n > 0) out.trackNumber = n;
            } else if (type === 'covr' && payload.length > 16) {
              out.artworkBytes = payload;
              out.artworkMime = dataType === 14 ? 'image/png' : 'image/jpeg';
            }
          }
          itemPos += subSize;
        }
      }
      pos += size;
    }
  };

  walk(0, bytes.length);
  return out;
}

export async function extractFileTags(file: File): Promise<ParsedAudioTags> {
  try {
    // Read up to 2MB from the start (covers large embedded covers in ID3v2 / FLAC / MP4)
    const headLen = Math.min(file.size, 2 * 1024 * 1024);
    const headBuf = await file.slice(0, headLen).arrayBuffer();
    const head = new Uint8Array(headBuf);

    let parsed: ParsedAudioTags = {};

    if (head.length >= 4 && head[0] === 0x49 && head[1] === 0x44 && head[2] === 0x33) {
      parsed = parseId3v2(head);
    } else if (head.length >= 4 && head[0] === 0x66 && head[1] === 0x4c && head[2] === 0x61 && head[3] === 0x43) {
      parsed = parseFlacMetadata(head);
    } else if (
      head.length >= 8 &&
      String.fromCharCode(head[4], head[5], head[6], head[7]) === 'ftyp'
    ) {
      // MP4/M4A moov atom may live near the end if not fast-start
      parsed = parseMp4Atoms(head);
      if (!parsed.title && file.size > headLen) {
        const tailStart = Math.max(0, file.size - 2 * 1024 * 1024);
        const tailBuf = await file.slice(tailStart, file.size).arrayBuffer();
        parsed = parseMp4Atoms(new Uint8Array(tailBuf));
      }
    }

    // ID3v1 fallback at last 128 bytes for MP3s without ID3v2
    if (!parsed.title && file.size >= 128) {
      const v1Buf = await file.slice(file.size - 128, file.size).arrayBuffer();
      const v1 = parseId3v1(new Uint8Array(v1Buf));
      parsed = { ...v1, ...parsed };
    }

    return parsed;
  } catch {
    return {};
  }
}

export function measureAudioDuration(objectUrl: string): Promise<number> {
  if (typeof Audio === 'undefined') return Promise.resolve(0);
  return new Promise((resolve) => {
    const audio = new Audio();
    let settled = false;
    const finish = (sec: number) => {
      if (settled) return;
      settled = true;
      audio.src = '';
      resolve(Number.isFinite(sec) && sec > 0 ? Math.round(sec) : 0);
    };
    const timer = window.setTimeout(() => finish(0), 2500);
    audio.preload = 'metadata';
    audio.onloadedmetadata = () => {
      window.clearTimeout(timer);
      finish(audio.duration);
    };
    audio.onerror = () => {
      window.clearTimeout(timer);
      finish(0);
    };
    audio.src = objectUrl;
  });
}
