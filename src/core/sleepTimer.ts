export interface SleepTimerState {
  active: boolean;
  mode: 'minutes' | 'end-of-song';
  selectedMinutes: number; // 15 | 30 | 45 | 60 | 90
  remainingSec: number;
  totalSec: number;
  fadeLast10Sec: boolean;
}

export function computeFadeVolume(
  remainingSec: number,
  fadeEnabled: boolean,
  baseVolume: number,
): number {
  const safeBase = Math.max(0, Math.min(1, baseVolume));
  if (!fadeEnabled) return safeBase;
  if (remainingSec <= 0) return 0;
  if (remainingSec >= 10) return safeBase;
  return Number(((remainingSec / 10) * safeBase).toFixed(4));
}

export function formatStopAtTime(
  durationMinutes: number,
  now: Date = new Date(),
): string {
  const target = new Date(now.getTime() + durationMinutes * 60 * 1000);
  const hh = String(target.getHours()).padStart(2, '0');
  const mm = String(target.getMinutes()).padStart(2, '0');
  return `${hh}:${mm}`;
}

export function formatSleepMinutesLabel(remainingSec: number): string {
  const mins = Math.ceil(remainingSec / 60);
  return `${mins} min`;
}
