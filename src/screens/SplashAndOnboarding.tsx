import React, { useRef, useState } from 'react';
import { Disc3, FolderOpen, Music2, Sparkles } from 'lucide-react';
import { GlassCircleButton, LimePillButton } from '../components/GlassUI';
import { LulamaMark } from '../components/LulamaLogo';
import { PhoneMusicPickerButtons } from '../components/PhoneMusicPicker';
import { DEFAULT_PERSON_ART } from '../core/brand';
import { spacedWordmark } from '../core/identity';
import { useLulama } from '../state/LulamaContext';

export const SplashScreen: React.FC = () => {
  const { identity, skin } = useLulama();
  return (
    <div
      className="relative w-full h-full flex flex-col items-center justify-center overflow-hidden"
      style={{ backgroundColor: skin.tone }}
    >
      <img
        src={DEFAULT_PERSON_ART}
        alt=""
        aria-hidden="true"
        className="absolute inset-0 w-full h-full object-cover opacity-30 scale-110"
        style={{ filter: 'blur(26px)' }}
      />
      <div
        aria-hidden="true"
        className="absolute inset-0"
        style={{
          background:
            'radial-gradient(circle at 50% 44%, rgba(21,88,201,0.34) 0%, rgba(3,4,7,0.92) 64%, #030407 100%)',
        }}
      />
      <div className="relative z-10 flex flex-col items-center text-center px-6">
        <LulamaMark size={48} accentColor={skin.accent} />
        <div className="mt-6 text-xl font-light text-white tracking-[0.42em]">
          {spacedWordmark(identity.appName)}
        </div>
        <div className="mt-2.5 text-[11px] text-white/60 tracking-[0.24em] uppercase">
          YOUR MUSIC · YOUR WAY
        </div>
      </div>
      <div className="absolute bottom-14 w-36 h-[3px] rounded-full bg-white/15 overflow-hidden">
        <div
          className="h-full w-1/2 rounded-full transition-all duration-500"
          style={{ backgroundColor: skin.accent }}
        />
      </div>
    </div>
  );
};

const ORBIT_ANGLES = [270, 332, 28, 90, 152, 212];

export const OnboardingScreen: React.FC = () => {
  const {
    tracks,
    identity,
    setIdentity,
    completeOnboarding,
    importAudioFiles,
    skin,
  } = useLulama();

  const [step, setStep] = useState<0 | 1 | 2>(0);
  const [nameInput, setNameInput] = useState(identity.greetingName);
  const fileRef = useRef<HTMLInputElement | null>(null);

  const albumCount = new Set(tracks.map((t) => t.album)).size;
  const artistCount = new Set(tracks.map((t) => t.artist)).size;

  const orbitArtworks = tracks
    .filter((t) => !t.isFallbackArt)
    .slice(0, 6)
    .map((t) => t.artworkUrl);

  const handleFinish = () => {
    setIdentity({
      ...identity,
      greetingName: nameInput.trim(),
    });
    completeOnboarding();
  };

  return (
    <div
      className="relative w-full h-full flex flex-col justify-between overflow-hidden px-6 pt-12 pb-8"
      style={{
        background: `linear-gradient(180deg, rgba(21,88,201,0.58) 0%, rgba(3,4,7,0.96) 52%, ${skin.tone} 100%)`,
      }}
    >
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

      {/* Top Skip */}
      <div className="flex justify-end">
        <button
          type="button"
          onClick={completeOnboarding}
          className="h-10 px-4 rounded-full bg-white/12 border border-white/30 text-xs font-medium text-white backdrop-blur-md cursor-pointer"
        >
          Skip
        </button>
      </div>

      {/* Orbit Graphic — fills with real imported covers, otherwise clean glass slots */}
      <div className="relative mx-auto w-[290px] h-[290px] flex items-center justify-center my-2">
        <div
          aria-hidden="true"
          className="absolute inset-0 rounded-full border border-white/15"
        />
        <div
          aria-hidden="true"
          className="absolute inset-9 rounded-full border border-white/15"
        />
        <div className="relative z-10 w-[104px] h-[104px] rounded-[30px] overflow-hidden border border-white/25 shadow-2xl">
          <img
            src={DEFAULT_PERSON_ART}
            alt="LULAMA centre mark"
            className="w-full h-full object-cover"
          />
        </div>

        {ORBIT_ANGLES.map((angle, idx) => {
          const rad = (angle * Math.PI) / 180;
          const x = Math.round(Math.cos(rad) * 130);
          const y = Math.round(Math.sin(rad) * 130);
          const realArt = orbitArtworks[idx];
          return (
            <div
              key={idx}
              style={{ transform: `translate(${x}px, ${y}px)` }}
              className="absolute w-11 h-11 rounded-xl overflow-hidden border border-white/20 bg-white/10 backdrop-blur-md shadow-lg flex items-center justify-center text-white/65"
            >
              {realArt ? (
                <img src={realArt} alt="" className="w-full h-full object-cover" />
              ) : idx % 2 === 0 ? (
                <Disc3 className="w-4 h-4" />
              ) : (
                <Music2 className="w-4 h-4" />
              )}
            </div>
          );
        })}
      </div>

      {/* Copy & Steps */}
      <div className="space-y-5">
        {step === 0 && (
          <div>
            <h1 className="font-display text-[42px] leading-[1.02] tracking-[-0.03em] font-semibold text-white">
              Your music.
              <span className="block font-light text-white/70">Your way.</span>
            </h1>
            <p className="mt-3 text-sm leading-relaxed text-white/75 max-w-sm">
              {identity.appName} plays only the real audio files on your phone, and extracts colour from your songs&apos; own covers. No mock songs, no internet, nothing leaves your device.
            </p>
          </div>
        )}

        {step === 1 && (
          <div className="space-y-3">
            <h1 className="font-display text-[38px] leading-[1.04] tracking-[-0.03em] font-semibold text-white tabular-nums">
              {tracks.length > 0 ? (
                <>
                  Found {tracks.length.toLocaleString()}
                  <span className="block font-light text-white/70">
                    song{tracks.length === 1 ? '' : 's'} on phone.
                  </span>
                </>
              ) : (
                <>
                  Select your
                  <span className="block font-light text-white/70">phone music.</span>
                </>
              )}
            </h1>
            <p className="text-sm text-white/75">
              {tracks.length > 0
                ? `${albumCount} albums · ${artistCount} artists · stored offline in your library.`
                : 'Pick MP3, FLAC, WAV, AAC/M4A or OGG files — or select your whole Music folder.'}
            </p>
            <PhoneMusicPickerButtons compact />
            <button
              type="button"
              onClick={() => fileRef.current?.click()}
              className="inline-flex items-center gap-2 text-xs text-white/70 hover:text-white underline underline-offset-4 cursor-pointer"
            >
              <FolderOpen className="w-3.5 h-3.5" /> Add more audio or .lrc files
            </button>
          </div>
        )}

        {step === 2 && (
          <div>
            <h1 className="font-display text-[38px] leading-[1.06] tracking-[-0.03em] font-semibold text-white">
              What should
              <span className="block font-light text-white/70">we call you?</span>
            </h1>
            <div className="mt-4">
              <label className="block text-[11px] uppercase tracking-[0.14em] text-white/60 mb-1.5">
                Greeting Name (Optional)
              </label>
              <input
                value={nameInput}
                onChange={(e) => setNameInput(e.target.value.slice(0, 24))}
                placeholder="Enter your name"
                className="w-full h-12 px-4 rounded-2xl bg-white/10 border border-white/25 text-white text-base backdrop-blur-md focus:outline-none focus:border-white"
              />
              <div className="mt-2 text-sm text-white/75">
                Preview: <span className="font-medium text-white">Hi,</span>{' '}
                <span className="font-light text-white/65">
                  {nameInput.trim() || 'there'}
                </span>
              </div>
            </div>
          </div>
        )}

        {/* Dots */}
        <div className="flex items-center gap-2" aria-hidden="true">
          {[0, 1, 2].map((i) => (
            <span
              key={i}
              className="h-1.5 rounded-full transition-all duration-300"
              style={{
                width: step === i ? 24 : 6,
                backgroundColor: step === i ? skin.accent : 'rgba(255,255,255,0.28)',
              }}
            />
          ))}
        </div>

        {/* Primary CTA */}
        <div className="flex items-center gap-3">
          {step === 0 && (
            <LimePillButton className="w-full h-14 text-base" onClick={() => setStep(1)}>
              Find my music
            </LimePillButton>
          )}
          {step === 1 && (
            <LimePillButton className="w-full h-14 text-base" onClick={() => setStep(2)}>
              Continue
            </LimePillButton>
          )}
          {step === 2 && (
            <>
              <GlassCircleButton size={54} onClick={() => setStep(1)} aria-label="Back">
                <Sparkles className="w-5 h-5" />
              </GlassCircleButton>
              <LimePillButton className="flex-1 h-14 text-base" onClick={handleFinish}>
                Start listening
              </LimePillButton>
            </>
          )}
        </div>
      </div>
    </div>
  );
};
