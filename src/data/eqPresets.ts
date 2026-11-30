import type { EqPreset } from '../types/lulama';

export const EQ_PRESETS: EqPreset[] = [
  { id: 'normal', name: 'Normal', bassDb: 0, bands: [0, 0, 0, 0, 0] },
  { id: 'bass-boost', name: 'Bass Boost', bassDb: 9, bands: [9, 5, 0, 0, 1] },
  { id: 'deep-bass', name: 'Deep Bass', bassDb: 12, bands: [12, 7, 1, -1, 1] },
  { id: 'pop', name: 'Pop', bassDb: 3, bands: [3, 4, 1, 3, 4] },
  { id: 'rock', name: 'Rock', bassDb: 5, bands: [5, 3, -1, 4, 6] },
  { id: 'classical', name: 'Classical', bassDb: 1, bands: [2, 1, 0, 2, 4] },
  { id: 'jazz', name: 'Jazz', bassDb: 3, bands: [3, 2, 1, 3, 4] },
  { id: 'electronic', name: 'Electronic', bassDb: 7, bands: [7, 4, -2, 3, 5] },
  { id: 'vocal', name: 'Vocal', bassDb: 0, bands: [-2, 0, 5, 4, 2] },
  { id: 'custom', name: 'Custom', bassDb: 6, bands: [6, 3, 0, 2, 2] },
];

export const EQ_BAND_LABELS = ['60', '230', '910', '3.6k', '14k'] as const;
export const EQ_BAND_FREQS = [60, 230, 910, 3600, 14000] as const;
