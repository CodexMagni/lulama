export function formatDuration(totalSeconds: number): string {
  const safe = Math.max(0, Math.floor(totalSeconds));
  const mins = Math.floor(safe / 60);
  const secs = safe % 60;
  return `${mins}:${secs.toString().padStart(2, '0')}`;
}

export function formatMinutes(totalSeconds: number): number {
  return Math.max(0, Math.round(totalSeconds / 60));
}

export function formatTrackIndex(indexZeroBased: number): string {
  return String(indexZeroBased + 1).padStart(2, '0');
}

export function formatClock(date: Date = new Date()): {
  time: string;
  dateLabel: string;
  dateDotLabel: string;
} {
  const hh = String(date.getHours()).padStart(2, '0');
  const mm = String(date.getMinutes()).padStart(2, '0');
  const weekday = date.toLocaleDateString('en-GB', { weekday: 'long' });
  const day = date.getDate();
  const month = date.toLocaleDateString('en-GB', { month: 'long' });
  return {
    time: `${hh}:${mm}`,
    dateLabel: `${weekday}, ${day} ${month}`,
    dateDotLabel: `${weekday} · ${day} ${month}`,
  };
}
