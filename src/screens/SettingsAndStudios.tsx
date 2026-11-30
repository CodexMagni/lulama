import React, { useRef, useState } from 'react';
import {
  AlertTriangle,
  Check,
  ChevronLeft,
  ChevronRight,
  Download,
  Upload,
} from 'lucide-react';
import { GlassCircleButton, GlassSwitch, LimePillButton } from '../components/GlassUI';
import { AppIconBadge, LulamaMark } from '../components/LulamaLogo';
import {
  contrastRatio,
  normalizeHex,
  pickContrastingText,
  rgbaFromHex,
} from '../core/atmosphere';
import {
  enforceAppNameInput,
  MAX_APP_NAME_LENGTH,
  spacedWordmark,
  validateAppName,
} from '../core/identity';
import {
  decodeSkinCode,
  encodeSkinCode,
  SKIN_PRESETS,
  TONE_SWATCHES,
} from '../core/skinCodec';
import { EQ_PRESETS } from '../data/eqPresets';
import { DEFAULT_PERSON_ART } from '../core/brand';
import { useLulama } from '../state/LulamaContext';
import type { AppIconOption, CutoutType, SkinConfig } from '../types/lulama';

export const SettingsScreen: React.FC = () => {
  const {
    identity,
    skin,
    settings,
    updateSettings,
    eqPresetId,
    minutesThisMonth,
    tracks,
    navigate,
    rescanLibrary,
    pickMusicFolder,
    clearLibrary,
    importAudioFiles,
    exportBackupJson,
    importBackupJson,
    showToast,
  } = useLulama();

  const fileRef = useRef<HTMLInputElement | null>(null);
  const folderRef = useRef<HTMLInputElement | null>(null);
  const backupRef = useRef<HTMLInputElement | null>(null);
  const accentInk = pickContrastingText(skin.accent);
  const eqName = EQ_PRESETS.find((p) => p.id === eqPresetId)?.name ?? 'Custom';

  const handleExportBackup = () => {
    const json = exportBackupJson();
    const blob = new Blob([json], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `lulama-backup-${new Date().toISOString().slice(0, 10)}.json`;
    a.click();
    URL.revokeObjectURL(url);
    showToast('Backup exported');
  };

  return (
    <div className="flex-1 flex flex-col min-h-0 overflow-y-auto px-5 pt-4 pb-6 space-y-6">
      <input
        ref={fileRef}
        type="file"
        accept="audio/*,.mp3,.flac,.wav,.aac,.m4a,.ogg,.opus,.lrc"
        multiple
        className="hidden"
        onChange={(e) => {
          if (e.target.files && e.target.files.length > 0) {
            void importAudioFiles(e.target.files);
          }
          e.target.value = '';
        }}
      />
      <input
        ref={folderRef}
        type="file"
        multiple
        // @ts-expect-error webkitdirectory supported in Chromium/WebKit
        webkitdirectory=""
        directory=""
        className="hidden"
        onChange={(e) => {
          if (e.target.files && e.target.files.length > 0) {
            void importAudioFiles(e.target.files);
          }
          e.target.value = '';
        }}
      />
      <input
        ref={backupRef}
        type="file"
        accept="application/json"
        className="hidden"
        onChange={(e) => {
          const f = e.target.files?.[0];
          if (!f) return;
          const reader = new FileReader();
          reader.onload = () => {
            if (typeof reader.result === 'string') {
              const ok = importBackupJson(reader.result);
              if (!ok) showToast('Invalid backup file');
            }
          };
          reader.readAsText(f);
        }}
      />

      <header>
        <h1 className="font-display text-[34px] font-bold text-white">Settings</h1>
      </header>

      {/* Profile Card */}
      <button
        type="button"
        onClick={() => navigate('identityStudio')}
        className="w-full p-4 rounded-[26px] bg-white/8 border border-white/22 backdrop-blur-md flex items-center gap-3.5 text-left cursor-pointer hover:bg-white/12 transition-colors"
      >
        <img
          src={identity.pageImageUrl || DEFAULT_PERSON_ART}
          alt={identity.greetingName || 'Listener'}
          className="w-14 h-14 rounded-full object-cover border border-white/20 shrink-0"
        />
        <div className="min-w-0 flex-1">
          <div className="text-base font-semibold text-white truncate">
            {identity.greetingName.trim() || 'Listener'}
          </div>
          <div className="text-xs text-white/65 tabular-nums">
            {minutesThisMonth.toLocaleString()} minutes played · {tracks.length} songs
          </div>
        </div>
        <ChevronRight className="w-4 h-4 text-white/55" />
      </button>

      {/* MAKE IT YOURS */}
      <section>
        <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2">
          MAKE IT YOURS
        </h2>
        <div className="rounded-[24px] bg-white/6 border border-white/18 divide-y divide-white/10 overflow-hidden">
          <button
            type="button"
            onClick={() => navigate('identityStudio')}
            className="w-full h-14 px-4 flex items-center justify-between text-left hover:bg-white/5 cursor-pointer"
          >
            <span className="text-sm font-medium text-white">Identity Studio</span>
            <span className="flex items-center gap-2 text-xs text-white/65">
              {identity.appName} <ChevronRight className="w-4 h-4" />
            </span>
          </button>
          <button
            type="button"
            onClick={() => navigate('designStudio')}
            className="w-full h-14 px-4 flex items-center justify-between text-left hover:bg-white/5 cursor-pointer"
          >
            <span className="text-sm font-medium text-white">Design Studio</span>
            <span className="flex items-center gap-2 text-xs text-white/65">
              {skin.name} <ChevronRight className="w-4 h-4" />
            </span>
          </button>
        </div>
      </section>

      {/* PLAYBACK */}
      <section>
        <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2">
          PLAYBACK
        </h2>
        <div className="rounded-[24px] bg-white/6 border border-white/18 divide-y divide-white/10 overflow-hidden">
          <div className="h-14 px-4 flex items-center justify-between">
            <span className="text-sm text-white">Colour from artwork</span>
            <GlassSwitch
              checked={settings.colourFromArtwork}
              onChange={(v) => updateSettings({ colourFromArtwork: v })}
              label="Colour from artwork"
            />
          </div>
          <div className="h-14 px-4 flex items-center justify-between">
            <span className="text-sm text-white">Notch music pill</span>
            <GlassSwitch
              checked={settings.notchMusicPill}
              onChange={(v) => updateSettings({ notchMusicPill: v })}
              label="Notch music pill"
            />
          </div>
          {settings.notchMusicPill && (
            <div className="px-4 py-3 flex items-center justify-between gap-2">
              <span className="text-xs text-white/70">Cutout style</span>
              <div className="flex flex-wrap gap-1.5 justify-end">
                {(
                  [
                    { id: 'dynamic-island', label: 'Island' },
                    { id: 'punch-hole', label: 'Punch' },
                    { id: 'classic-notch', label: 'Notch' },
                    { id: 'none', label: 'Pill' },
                  ] as Array<{ id: CutoutType; label: string }>
                ).map((c) => {
                  const active = settings.cutoutType === c.id;
                  return (
                    <button
                      key={c.id}
                      type="button"
                      onClick={() => updateSettings({ cutoutType: c.id })}
                      style={
                        active
                          ? { backgroundColor: skin.accent, color: accentInk }
                          : { backgroundColor: 'rgba(255,255,255,0.08)', color: '#FFFFFF' }
                      }
                      className="h-7 px-2.5 rounded-full text-[11px] font-medium cursor-pointer"
                    >
                      {c.label}
                    </button>
                  );
                })}
              </div>
            </div>
          )}

          <div className="h-14 px-4 flex items-center justify-between gap-2">
            <span className="text-sm text-white">Hold to seek</span>
            <div className="flex items-center gap-1.5">
              {([5, 10, 15] as const).map((sec) => {
                const active = settings.holdSeekStepSec === sec;
                return (
                  <button
                    key={sec}
                    type="button"
                    onClick={() => updateSettings({ holdSeekStepSec: sec })}
                    style={
                      active
                        ? { backgroundColor: skin.accent, color: accentInk }
                        : {
                            backgroundColor: 'rgba(255,255,255,0.08)',
                            color: '#FFFFFF',
                            border: '1px solid rgba(255,255,255,0.2)',
                          }
                    }
                    className="h-8 px-3 rounded-full text-xs font-semibold tabular-nums cursor-pointer"
                  >
                    {sec}s
                  </button>
                );
              })}
            </div>
          </div>

          <button
            type="button"
            onClick={() => navigate('equaliser')}
            className="w-full h-14 px-4 flex items-center justify-between text-left hover:bg-white/5 cursor-pointer"
          >
            <span className="text-sm text-white">Equaliser &amp; bass</span>
            <span className="flex items-center gap-2 text-xs text-white/65">
              {eqName} <ChevronRight className="w-4 h-4" />
            </span>
          </button>

          <button
            type="button"
            onClick={() => navigate('sleepTimer')}
            className="w-full h-14 px-4 flex items-center justify-between text-left hover:bg-white/5 cursor-pointer"
          >
            <span className="text-sm text-white">Sleep timer</span>
            <ChevronRight className="w-4 h-4 text-white/65" />
          </button>

          <button
            type="button"
            onClick={() => navigate('voice')}
            className="w-full h-14 px-4 flex items-center justify-between text-left hover:bg-white/5 cursor-pointer"
          >
            <span className="text-sm text-white">Voice control</span>
            <ChevronRight className="w-4 h-4 text-white/65" />
          </button>

          <button
            type="button"
            onClick={() => navigate('lockMode')}
            className="w-full h-14 px-4 flex items-center justify-between text-left hover:bg-white/5 cursor-pointer"
          >
            <span className="text-sm text-white">Lock Mode</span>
            <ChevronRight className="w-4 h-4 text-white/65" />
          </button>

          <button
            type="button"
            onClick={() => navigate('landscape')}
            className="w-full h-14 px-4 flex items-center justify-between text-left hover:bg-white/5 cursor-pointer"
          >
            <span className="text-sm text-white">Landscape clock layout</span>
            <ChevronRight className="w-4 h-4 text-white/65" />
          </button>

          <div className="h-14 px-4 flex items-center justify-between">
            <span className="text-sm text-white">Gapless playback</span>
            <GlassSwitch
              checked={settings.gapless}
              onChange={(v) => updateSettings({ gapless: v })}
              label="Gapless playback"
            />
          </div>

          <div className="px-4 py-3 flex items-center justify-between gap-3">
            <span className="text-sm text-white">Crossfade</span>
            <div className="flex items-center gap-2">
              <input
                type="range"
                min={0}
                max={12}
                value={settings.crossfadeSec}
                onChange={(e) => updateSettings({ crossfadeSec: Number(e.target.value) })}
                aria-label="Crossfade seconds"
                className="w-24 accent-[#D4FF24] cursor-pointer"
              />
              <span className="text-xs tabular-nums text-white/65 w-7 text-right">
                {settings.crossfadeSec}s
              </span>
            </div>
          </div>
        </div>
      </section>

      {/* LIBRARY & ABOUT */}
      <section>
        <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2">
          LIBRARY &amp; ABOUT
        </h2>
        <div className="rounded-[24px] bg-white/6 border border-white/18 divide-y divide-white/10 overflow-hidden">
          <button
            type="button"
            onClick={() => void rescanLibrary()}
            className="w-full h-14 px-4 flex items-center justify-between text-left hover:bg-white/5 cursor-pointer"
          >
            <span className="text-sm text-white">Scan Music folder</span>
            <span className="text-xs text-white/60">
              {settings.lastScanAt > 0
                ? `Last: ${new Date(settings.lastScanAt).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}`
                : 'Not scanned yet'}
            </span>
          </button>
          <button
            type="button"
            onClick={async () => {
              const res = await pickMusicFolder();
              if (res === 'unsupported') folderRef.current?.click();
            }}
            className="w-full h-14 px-4 flex items-center justify-between text-left hover:bg-white/5 cursor-pointer"
          >
            <span className="text-sm text-white">Choose phone Music folder</span>
            <span className="text-xs text-white/60">Auto-reads tags &amp; .lrc</span>
          </button>
          <button
            type="button"
            onClick={() => fileRef.current?.click()}
            className="w-full h-14 px-4 flex items-center justify-between text-left hover:bg-white/5 cursor-pointer"
          >
            <span className="text-sm text-white">Select audio files</span>
            <span className="text-xs text-white/60">MP3 · FLAC · WAV · AAC · OGG</span>
          </button>
          {tracks.length > 0 && (
            <button
              type="button"
              onClick={() => void clearLibrary()}
              className="w-full h-14 px-4 flex items-center justify-between text-left hover:bg-white/5 cursor-pointer"
            >
              <span className="text-sm text-rose-300">Clear loaded songs</span>
              <span className="text-xs text-white/55">{tracks.length} songs</span>
            </button>
          )}
          <div className="h-14 px-4 flex items-center justify-between">
            <span className="text-sm text-white">Local backup</span>
            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={handleExportBackup}
                className="h-8 px-3 rounded-full bg-white/10 border border-white/20 text-xs text-white inline-flex items-center gap-1 cursor-pointer"
              >
                <Download className="w-3.5 h-3.5" /> Export
              </button>
              <button
                type="button"
                onClick={() => backupRef.current?.click()}
                className="h-8 px-3 rounded-full bg-white/10 border border-white/20 text-xs text-white inline-flex items-center gap-1 cursor-pointer"
              >
                <Upload className="w-3.5 h-3.5" /> Import
              </button>
            </div>
          </div>
          <div className="h-12 px-4 flex items-center justify-between text-xs text-white/55">
            <span>Version 1.0 · offline, no AI</span>
            <span>{identity.appName}</span>
          </div>
        </div>
      </section>
    </div>
  );
};

export const IdentityStudioScreen: React.FC = () => {
  const { identity, setIdentity, resetIdentity, goBack, skin } = useLulama();

  const [appName, setAppName] = useState(identity.appName);
  const [greetingName, setGreetingName] = useState(identity.greetingName);
  const [appIcon, setAppIcon] = useState<AppIconOption>(identity.appIcon);
  const [pageImageUrl, setPageImageUrl] = useState(identity.pageImageUrl);
  const [pageImageDim, setPageImageDim] = useState(identity.pageImageDim);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);
  const imgInputRef = useRef<HTMLInputElement | null>(null);

  const validation = validateAppName(appName);
  const charCount = appName.length;
  const atLimit = charCount >= MAX_APP_NAME_LENGTH;

  const handleSave = () => {
    const check = validateAppName(appName);
    if (!check.valid) {
      setErrorMsg(check.error ?? 'Invalid name');
      return;
    }
    setErrorMsg(null);
    setIdentity({
      appName: check.trimmed,
      greetingName: greetingName.trim(),
      appIcon,
      pageImageUrl,
      pageImageDim,
    });
  };

  return (
    <div className="flex-1 flex flex-col min-h-0 overflow-y-auto pb-6">
      <input
        ref={imgInputRef}
        type="file"
        accept="image/*"
        className="hidden"
        onChange={(e) => {
          const f = e.target.files?.[0];
          if (f) setPageImageUrl(URL.createObjectURL(f));
        }}
      />

      {/* Live Header Preview */}
      <div className="relative h-[220px] shrink-0 overflow-hidden">
        <img
          src={pageImageUrl || DEFAULT_PERSON_ART}
          alt="Header preview"
          className="w-full h-full object-cover"
        />
        <div
          className="absolute inset-0"
          style={{
            background: `linear-gradient(180deg, rgba(3,4,7,${pageImageDim}) 0%, #030407 100%)`,
          }}
        />
        <header className="absolute top-4 inset-x-5 flex items-center justify-between">
          <GlassCircleButton size={42} aria-label="Back" onClick={goBack}>
            <ChevronLeft className="w-5 h-5" />
          </GlassCircleButton>
          <span className="text-base font-medium text-white">Identity Studio</span>
          <div className="w-[42px]" />
        </header>

        <div className="absolute bottom-4 inset-x-5 flex items-center justify-between gap-2">
          <div className="flex items-center gap-2.5 min-w-0">
            <LulamaMark size={20} accentColor={skin.accent} />
            <span className="text-xs text-white tracking-[0.34em] truncate">
              {spacedWordmark(appName || 'LULAMA')}
            </span>
          </div>
          <button
            type="button"
            onClick={() => imgInputRef.current?.click()}
            className="h-9 px-3.5 rounded-full bg-white/12 border border-white/30 text-xs font-medium text-white backdrop-blur-md shrink-0 cursor-pointer"
          >
            Change page image
          </button>
        </div>
      </div>

      <div className="px-5 pt-4 space-y-5">
        {/* Image Dim Slider */}
        <div className="flex items-center justify-between gap-3">
          <span className="text-xs text-white/65">Header dim</span>
          <input
            type="range"
            min={0.1}
            max={0.85}
            step={0.05}
            value={pageImageDim}
            onChange={(e) => setPageImageDim(Number(e.target.value))}
            aria-label="Header image dimness"
            className="w-40 accent-[#D4FF24] cursor-pointer"
          />
        </div>

        {/* App Name (1..15 chars) */}
        <div>
          <div className="flex items-center justify-between mb-1.5">
            <label
              htmlFor="identity-app-name"
              className="text-[11px] uppercase tracking-[0.14em] text-white/60"
            >
              APP NAME
            </label>
            <span
              className={`text-xs tabular-nums font-medium ${
                atLimit ? 'text-[#FF8A8A]' : 'text-white/65'
              }`}
            >
              {charCount} / {MAX_APP_NAME_LENGTH}
            </span>
          </div>
          <input
            id="identity-app-name"
            value={appName}
            maxLength={MAX_APP_NAME_LENGTH}
            onChange={(e) => {
              setAppName(enforceAppNameInput(e.target.value));
              setErrorMsg(null);
            }}
            className="w-full h-12 px-4 rounded-2xl bg-white/8 border border-white/25 text-base text-white focus:outline-none focus:border-white"
          />
          {errorMsg || (!validation.valid && appName.length === 0) ? (
            <p className="mt-1.5 text-xs text-[#FF8A8A]">
              {errorMsg ?? validation.error}
            </p>
          ) : (
            <p className="mt-1.5 text-xs text-white/55">
              Up to 15 letters, e.g. Phathutshedzo.
            </p>
          )}
        </div>

        {/* App Icon */}
        <div>
          <div className="text-[11px] uppercase tracking-[0.14em] text-white/60 mb-2.5">
            APP ICON
          </div>
          <div className="flex items-center gap-3 overflow-x-auto py-1">
            {(['person', 'black', 'white', 'cobalt', 'lime'] as AppIconOption[]).map(
              (variant) => (
                <button
                  key={variant}
                  type="button"
                  aria-label={`Select ${variant} app icon`}
                  onClick={() => setAppIcon(variant)}
                  className="cursor-pointer rounded-2xl"
                >
                  <AppIconBadge
                    variant={variant}
                    size={54}
                    selected={appIcon === variant}
                  />
                </button>
              ),
            )}
          </div>
        </div>

        {/* Greeting Name */}
        <div>
          <label
            htmlFor="identity-greeting-name"
            className="block text-[11px] uppercase tracking-[0.14em] text-white/60 mb-1.5"
          >
            YOUR NAME IN THE GREETING
          </label>
          <input
            id="identity-greeting-name"
            value={greetingName}
            placeholder="Your name"
            onChange={(e) => setGreetingName(e.target.value.slice(0, 24))}
            className="w-full h-12 px-4 rounded-2xl bg-white/8 border border-white/25 text-base text-white focus:outline-none focus:border-white"
          />
          <div className="mt-2 font-display text-lg">
            <span className="font-medium text-white">Hi, </span>
            <span className="font-light text-white/62">
              {greetingName.trim() || 'there'}
            </span>
          </div>
        </div>

        <p className="text-[11px] leading-relaxed text-white/50">
          The new name shows everywhere inside the app. The name under the home-screen icon can only switch between a few built-in names on Android, and can&apos;t change on iPhone.
        </p>

        {/* Actions */}
        <div className="flex items-center gap-3 pt-1">
          <LimePillButton
            variant="glass"
            className="flex-1 h-13"
            onClick={() => {
              resetIdentity();
              setAppName('LULAMA');
              setGreetingName('');
              setAppIcon('person');
              setPageImageUrl(DEFAULT_PERSON_ART);
              setPageImageDim(0.48);
            }}
          >
            Reset
          </LimePillButton>
          <LimePillButton className="flex-1 h-13" onClick={handleSave}>
            Save
          </LimePillButton>
        </div>
      </div>
    </div>
  );
};

export const DesignStudioScreen: React.FC = () => {
  const { skin, savedSkins, setSkin, saveCurrentSkinAs, currentTrack, identity, goBack, showToast } =
    useLulama();

  const [draft, setDraft] = useState<SkinConfig>(skin);
  const [hexInput, setHexInput] = useState<string>(skin.tone);
  const [shareModal, setShareModal] = useState(false);
  const [importCode, setImportCode] = useState('');

  const accentInk = pickContrastingText(draft.accent);
  const textContrast = contrastRatio(draft.tone, '#FFFFFF');
  const accentContrast = contrastRatio(draft.accent, '#030407');
  const lowContrast = textContrast < 4.5 || accentContrast < 4.5;

  const shareCode = encodeSkinCode(draft);

  const applyDraft = (next: SkinConfig) => {
    setDraft(next);
    setHexInput(next.tone);
    setSkin(next);
  };

  return (
    <div className="flex-1 flex flex-col min-h-0 overflow-y-auto px-5 pt-4 pb-6 space-y-5">
      <header className="flex items-center justify-between">
        <GlassCircleButton size={42} aria-label="Back" onClick={goBack}>
          <ChevronLeft className="w-5 h-5" />
        </GlassCircleButton>
        <span className="text-base font-medium text-white">Design Studio</span>
        <div className="w-[42px]" />
      </header>

      {/* Live Preview Phone (200x240) */}
      <div
        style={{
          background: `linear-gradient(180deg, ${rgbaFromHex(draft.glow, 0.72)} 0%, ${draft.tone} 100%)`,
        }}
        className="mx-auto w-[200px] h-[240px] rounded-[28px] border border-white/25 overflow-hidden relative shadow-2xl flex flex-col justify-between p-3.5"
      >
        <img
          src={currentTrack?.artworkUrl || DEFAULT_PERSON_ART}
          alt="Skin preview"
          className="absolute inset-0 w-full h-full object-cover opacity-45"
        />
        <div
          aria-hidden="true"
          className="absolute inset-0"
          style={{
            background: `linear-gradient(180deg, ${rgbaFromHex(draft.glow, 0.45)} 0%, ${draft.tone} 92%)`,
          }}
        />
        <div className="relative z-10 flex items-center justify-between text-[10px] text-white/75">
          <span>{draft.player}</span>
          <span>{draft.nav}</span>
        </div>
        <div className="relative z-10 space-y-3">
          <div className="font-display text-xl font-bold leading-tight text-white line-clamp-2">
            {currentTrack?.title ?? identity.appName}
          </div>
          <div className="flex items-center justify-center gap-2.5">
            <span className="w-9 h-9 rounded-full bg-white/12 border border-white/30" />
            <span
              style={{
                backgroundColor:
                  draft.buttons === 'solid' ? draft.accent : 'rgba(255,255,255,0.18)',
                borderColor: draft.accent,
              }}
              className="w-11 h-11 rounded-full border"
            />
            <span className="w-9 h-9 rounded-full bg-white/12 border border-white/30" />
          </div>
        </div>
      </div>

      {/* Skins Row */}
      <div>
        <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2">
          SKINS · TAP ONE, THEN CHANGE ANY PART
        </h2>
        <div className="flex gap-2 overflow-x-auto pb-1">
          {savedSkins.map((preset) => {
            const active = draft.id === preset.id;
            return (
              <button
                key={preset.id}
                type="button"
                onClick={() => applyDraft(preset)}
                style={
                  active
                    ? { backgroundColor: draft.accent, color: accentInk }
                    : {
                        backgroundColor: 'rgba(255,255,255,0.08)',
                        color: '#FFFFFF',
                        border: '1px solid rgba(255,255,255,0.22)',
                      }
                }
                className="h-9 px-3.5 rounded-full text-xs font-medium inline-flex items-center gap-2 shrink-0 cursor-pointer"
              >
                <span
                  className="w-3 h-3 rounded-full border border-white/30"
                  style={{ backgroundColor: preset.glow }}
                />
                {preset.name}
              </button>
            );
          })}
        </div>
      </div>

      {/* Now Playing Style */}
      <div>
        <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2">
          NOW PLAYING STYLE
        </h2>
        <div className="flex gap-2">
          {(
            [
              { id: 'cinematic', label: 'Cinematic' },
              { id: 'vinylArc', label: 'Vinyl Arc' },
              { id: 'capsule', label: 'Capsule' },
            ] as const
          ).map((opt) => {
            const active = draft.player === opt.id;
            return (
              <button
                key={opt.id}
                type="button"
                onClick={() => applyDraft({ ...draft, player: opt.id })}
                style={
                  active
                    ? { backgroundColor: draft.accent, color: accentInk }
                    : {
                        backgroundColor: 'rgba(255,255,255,0.08)',
                        color: '#FFFFFF',
                        border: '1px solid rgba(255,255,255,0.22)',
                      }
                }
                className="h-9 px-4 rounded-full text-xs font-medium cursor-pointer"
              >
                {opt.label}
              </button>
            );
          })}
        </div>
      </div>

      {/* Buttons & Bottom Nav */}
      <div className="grid grid-cols-2 gap-3">
        <div>
          <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2">
            BUTTONS
          </h2>
          <div className="flex gap-2">
            {(['glass', 'solid'] as const).map((b) => (
              <button
                key={b}
                type="button"
                onClick={() => applyDraft({ ...draft, buttons: b })}
                style={
                  draft.buttons === b
                    ? { backgroundColor: draft.accent, color: accentInk }
                    : {
                        backgroundColor: 'rgba(255,255,255,0.08)',
                        color: '#FFFFFF',
                        border: '1px solid rgba(255,255,255,0.22)',
                      }
                }
                className="h-9 px-3.5 rounded-full text-xs font-medium capitalize cursor-pointer"
              >
                {b}
              </button>
            ))}
          </div>
        </div>

        <div>
          <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2">
            BOTTOM NAV
          </h2>
          <div className="flex gap-2">
            {(
              [
                { id: 'glassPill', label: 'Glass pill' },
                { id: 'iconsOnly', label: 'Icons only' },
              ] as const
            ).map((n) => (
              <button
                key={n.id}
                type="button"
                onClick={() => applyDraft({ ...draft, nav: n.id })}
                style={
                  draft.nav === n.id
                    ? { backgroundColor: draft.accent, color: accentInk }
                    : {
                        backgroundColor: 'rgba(255,255,255,0.08)',
                        color: '#FFFFFF',
                        border: '1px solid rgba(255,255,255,0.22)',
                      }
                }
                className="h-9 px-3 rounded-full text-xs font-medium cursor-pointer whitespace-nowrap"
              >
                {n.label}
              </button>
            ))}
          </div>
        </div>
      </div>

      {/* Background Tone Swatches + HEX + Contrast Check */}
      <div>
        <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2">
          BACKGROUND TONE
        </h2>
        <div className="flex items-center gap-2 flex-wrap">
          {TONE_SWATCHES.map((hex) => {
            const active = draft.tone.toUpperCase() === hex;
            return (
              <button
                key={hex}
                type="button"
                aria-label={`Tone ${hex}`}
                onClick={() => applyDraft({ ...draft, tone: hex })}
                style={{ backgroundColor: hex }}
                className={`w-9 h-9 rounded-full border cursor-pointer ${
                  active ? 'border-white ring-2 ring-white/40' : 'border-white/25'
                }`}
              />
            );
          })}
          <input
            value={hexInput}
            onChange={(e) => {
              const val = e.target.value;
              setHexInput(val);
              const norm = normalizeHex(val);
              if (norm) applyDraft({ ...draft, tone: norm });
            }}
            aria-label="Custom background HEX colour"
            className="h-9 w-24 px-3 rounded-full bg-white/8 border border-white/25 text-xs font-mono text-white"
          />
        </div>

        {/* Contrast indicator */}
        <div className="mt-2.5 flex items-center gap-2 text-xs">
          {lowContrast ? (
            <span className="text-amber-300 inline-flex items-center gap-1">
              <AlertTriangle className="w-3.5 h-3.5" /> Low contrast ({textContrast}:1) — recommended ≥ 4.5:1
            </span>
          ) : (
            <span className="text-white/65 inline-flex items-center gap-1">
              <Check className="w-3.5 h-3.5" style={{ color: draft.accent }} /> Text contrast {textContrast}:1 · Accent {accentContrast}:1
            </span>
          )}
        </div>
      </div>

      {/* Accent & Glow Quick Pickers */}
      <div className="grid grid-cols-2 gap-3">
        <label className="flex items-center justify-between px-3.5 h-11 rounded-2xl bg-white/6 border border-white/18 text-xs text-white">
          <span>Glow colour</span>
          <input
            type="color"
            value={draft.glow}
            onChange={(e) => applyDraft({ ...draft, glow: e.target.value.toUpperCase() })}
            className="w-7 h-7 rounded-full bg-transparent border-0 cursor-pointer"
          />
        </label>
        <label className="flex items-center justify-between px-3.5 h-11 rounded-2xl bg-white/6 border border-white/18 text-xs text-white">
          <span>Action accent</span>
          <input
            type="color"
            value={draft.accent}
            onChange={(e) => applyDraft({ ...draft, accent: e.target.value.toUpperCase() })}
            className="w-7 h-7 rounded-full bg-transparent border-0 cursor-pointer"
          />
        </label>
      </div>

      {/* Share / Apply Actions */}
      <div className="flex items-center gap-3 pt-1">
        <LimePillButton
          variant="glass"
          className="flex-1 h-13"
          onClick={() => setShareModal(true)}
        >
          Share design code
        </LimePillButton>
        <LimePillButton
          className="flex-1 h-13"
          onClick={() => {
            saveCurrentSkinAs(`${draft.name} Custom`);
            goBack();
          }}
        >
          Use this design
        </LimePillButton>
      </div>

      <div className="text-center">
        <button
          type="button"
          onClick={() => applyDraft(SKIN_PRESETS[0])}
          className="text-xs text-white/55 hover:text-white underline underline-offset-4 cursor-pointer"
        >
          Reset to Midnight Cobalt
        </button>
      </div>

      {shareModal && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label="Share or import design code"
          className="fixed inset-0 z-50 bg-black/75 backdrop-blur-sm flex items-center justify-center p-4"
          onClick={() => setShareModal(false)}
        >
          <div
            className="w-full max-w-md rounded-[28px] bg-[#0B0E17] border border-white/25 p-5 space-y-4"
            onClick={(e) => e.stopPropagation()}
          >
            <h3 className="font-display text-lg font-semibold text-white">
              Design code
            </h3>
            <div>
              <div className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-1">
                YOUR DESIGN CODE
              </div>
              <textarea
                readOnly
                value={shareCode}
                rows={3}
                className="w-full rounded-xl bg-black/50 border border-white/20 p-3 text-xs font-mono text-white/85"
              />
              <button
                type="button"
                onClick={async () => {
                  if (navigator.clipboard) {
                    await navigator.clipboard.writeText(shareCode);
                    showToast('Design code copied');
                  }
                }}
                className="mt-2 text-xs underline underline-offset-4 cursor-pointer"
                style={{ color: draft.accent }}
              >
                Copy code
              </button>
            </div>

            <div>
              <div className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-1">
                IMPORT A CODE
              </div>
              <input
                value={importCode}
                onChange={(e) => setImportCode(e.target.value)}
                placeholder="Paste LULAMA1:... code"
                className="w-full h-10 px-3 rounded-xl bg-white/8 border border-white/20 text-xs font-mono text-white"
              />
            </div>

            <div className="flex justify-end gap-2">
              <LimePillButton variant="glass" onClick={() => setShareModal(false)}>
                Close
              </LimePillButton>
              <LimePillButton
                onClick={() => {
                  const decoded = decodeSkinCode(importCode);
                  if (!decoded) {
                    showToast('Invalid design code');
                    return;
                  }
                  applyDraft(decoded);
                  setShareModal(false);
                  showToast(`Loaded "${decoded.name}"`);
                }}
              >
                Import
              </LimePillButton>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
