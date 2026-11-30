import type { LyricLine } from '../types/lulama';

const TIME_TAG_RE = /\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]/g;

export function parseLrc(raw: string): LyricLine[] {
  const lines: LyricLine[] = [];
  for (const rawLine of raw.split(/\r?\n/)) {
    const trimmed = rawLine.trim();
    if (!trimmed) continue;

    const tags: number[] = [];
    let match: RegExpExecArray | null;
    TIME_TAG_RE.lastIndex = 0;
    while ((match = TIME_TAG_RE.exec(trimmed)) !== null) {
      const min = parseInt(match[1], 10);
      const sec = parseInt(match[2], 10);
      const fracStr = match[3] || '0';
      const frac = parseInt(fracStr.padEnd(3, '0').slice(0, 3), 10) / 1000;
      tags.push(min * 60 + sec + frac);
    }

    const text = trimmed.replace(TIME_TAG_RE, '').trim();
    if (tags.length > 0 && text.length > 0) {
      for (const t of tags) {
        lines.push({ timeSec: Number(t.toFixed(2)), text });
      }
    }
  }
  return lines.sort((a, b) => a.timeSec - b.timeSec);
}

export function getActiveLyricIndex(
  lines: LyricLine[],
  currentSec: number,
): number {
  if (lines.length === 0) return -1;
  let active = 0;
  for (let i = 0; i < lines.length; i++) {
    if (lines[i].timeSec <= currentSec + 0.15) {
      active = i;
    } else {
      break;
    }
  }
  return active;
}

export function serializeLrc(lines: LyricLine[]): string {
  return [...lines]
    .sort((a, b) => a.timeSec - b.timeSec)
    .map((line) => {
      const mins = Math.floor(line.timeSec / 60);
      const secs = Math.floor(line.timeSec % 60);
      const cs = Math.floor((line.timeSec % 1) * 100);
      return `[${String(mins).padStart(2, '0')}:${String(secs).padStart(
        2,
        '0',
      )}.${String(cs).padStart(2, '0')}] ${line.text}`;
    })
    .join('\n');
}
