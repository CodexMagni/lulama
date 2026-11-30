import { formatDuration } from './durationFormat';

export const HOLD_DETECT_MS = 350;
export const HOLD_TICK_MS = 250;
export const HOLD_ACCEL_THRESHOLD_MS = 2000;

export interface HoldSeekSnapshot {
  isHolding: boolean;
  direction: 1 | -1;
  accumulatedDeltaSec: number;
  targetSec: number;
  bubbleText: string;
}

/**
 * Pure timing function for hold-to-seek:
 * - Before 350 ms: not yet holding (short tap)
 * - 350 ms .. 2000 ms: baseStepSec (5 / 10 / 15 s) every 250 ms
 * - After 2000 ms: 2 * baseStepSec every 250 ms
 */
export function computeHoldSeekStep(
  holdElapsedMs: number,
  baseStepSec: 5 | 10 | 15 = 5,
): number {
  if (holdElapsedMs < HOLD_DETECT_MS) return 0;
  return holdElapsedMs >= HOLD_ACCEL_THRESHOLD_MS
    ? baseStepSec * 2
    : baseStepSec;
}

export function applySeekClamp(
  currentSec: number,
  deltaSec: number,
  durationSec: number,
): number {
  const maxPos = Math.max(0, durationSec - 1);
  return Math.max(0, Math.min(maxPos, Math.round(currentSec + deltaSec)));
}

export function formatHoldBubble(
  accumulatedDeltaSec: number,
  targetSec: number,
): string {
  const sign = accumulatedDeltaSec >= 0 ? '+' : '−';
  const absDelta = Math.abs(Math.round(accumulatedDeltaSec));
  return `${sign}${absDelta} s → ${formatDuration(targetSec)}`;
}
