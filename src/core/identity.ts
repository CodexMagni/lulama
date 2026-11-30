export const MAX_APP_NAME_LENGTH = 15;

export interface NameValidationResult {
  valid: boolean;
  trimmed: string;
  length: number;
  error?: string;
}

export function enforceAppNameInput(raw: string): string {
  // Prevent typing a 16th character while preserving editable text up to 15 chars
  if (raw.length <= MAX_APP_NAME_LENGTH) return raw;
  return raw.slice(0, MAX_APP_NAME_LENGTH);
}

export function validateAppName(raw: string): NameValidationResult {
  const trimmed = raw.trim();
  if (trimmed.length === 0) {
    return {
      valid: false,
      trimmed,
      length: 0,
      error: 'App name cannot be empty (1–15 characters required).',
    };
  }
  if (trimmed.length > MAX_APP_NAME_LENGTH) {
    return {
      valid: false,
      trimmed: trimmed.slice(0, MAX_APP_NAME_LENGTH),
      length: MAX_APP_NAME_LENGTH,
      error: 'App name must be at most 15 characters.',
    };
  }
  return {
    valid: true,
    trimmed,
    length: trimmed.length,
  };
}

export function normalizeGreetingName(raw: string): string {
  const trimmed = raw.trim();
  if (!trimmed) return 'Phathu';
  return trimmed.slice(0, 24);
}

export function spacedWordmark(appName: string): string {
  const clean = appName.trim() || 'LULAMA';
  return clean.toUpperCase().split('').join(' ');
}
