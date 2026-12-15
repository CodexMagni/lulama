import React, { useRef, useState } from 'react';
import { Disc3, FolderOpen, Music2, Sparkles } from 'lucide-react';
import { GlassCircleButton, LimePillButton } from '../components/GlassUI';
import { LulamaMark } from '../components/LulamaLogo';
import { PhoneMusicPickerButtons } from '../components/PhoneMusicPicker';
import { rgbaFromHex } from '../core/atmosphere';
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
        className="absolute inset-0 w-full h-full object-cover opacity-28 scale-110"
        style={{ filter: 'blur(30px)' }}
      />
      <div
        aria-hidden="true"
        className="absolute inset-0"
        style={{
          background: [
            `radial-gradient(circle at 75% 24%, ${rgbaFromHex(skin.accent, 0.32)} 0%, transparent 48%)`,
            `radial-gradient(circle at 30% 42%, ${rgbaFromHex(skin.glow, 0.45)} 0%, transparent 56%)`,
            `linear-gradient(180deg, rgba(18,10,25,0.4) 0%, ${skin.tone} 92%)`,
          ].join(', '),
        }}
      />
      <div className="relative z-10 flex flex-col items-center text-center px-6">
        <div
          className="w-20 h-20 rounded-[28px] flex items-center justify-center border border-[#FFE5D6]/25 backdrop-blur-xl shadow-2xl"
          style={{ backgroundColor: 'rgba(255, 244, 238, 0.08)' }}
        >
          <LulamaMark size={40} accentColor={skin.accent} />
        </div>
        <div className="mt-6 text-xl font-light text-[#FFF9F6] tracking-[0.42em]">
          {spacedWordmark(identity.appName)}
        </div>
        <div className="mt-2.5 text-sm text-[#E5D9F2]/75 tracking-wide">
          Your music. <span className="font-editorial text-lg text-[#FFBE98]">Your way.</span>
        </div>
      </div>
      <div className="absolute bottom-14 w-40 h-[3px] rounded-full bg-white/15 overflow-hidden">
        <div
          className="h-full w-2/3 rounded-full transition-all duration-500"
          style={{
            background: `linear-gradient(90deg, ${skin.glow}, ${skin.accent})`,
          }}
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
      className="relative w-full h-full flex flex-col justify-between overflow-hidden px-6 pt-8 pb-7"
      style={{
        background: [
          `radial-gradient(circle at 80% 10%, ${rgbaFromHex(skin.accent, 0.3)} 0%, transparent 48%)`,
          `radial-gradient(circle at 20% 25%, ${rgbaFromHex(skin.glow, 0.48)} 0%, transparent 55%)`,
          `linear-gradient(180deg, #1E102C 0%, ${skin.tone} 68%)`,
        ].join(', '),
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

      {/* Top Row: Brand & Skip */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-2">
          <LulamaMark size={18} accentColor={skin.accent} />
          <span className="text-[11px] tracking-[0.32em] text-[#FFF9F6]/80">
            {spacedWordmark(identity.appName)}
          </span>
        </div>
        <button
          type="button"
          onClick={completeOnboarding}
          className="h-9 px-4 rounded-full bg-white/10 border border-[#FFE5D6]/24 text-xs font-medium text-[#FFF9F6] backdrop-blur-md cursor-pointer hover:bg-white/16"
        >
          Skip
        </button>
      </div>

      {/* Layered Spatial Preview Frame (Inspired by Reference Image 1) */}
      <div className="relative mx-auto w-full max-w-[320px] my-2">
        {/* Stacked backdrop depth cards */}
        <div
          aria-hidden="true"
          className="mx-6 h-4 rounded-t-[24px] border-t border-x border-[#FFE5D6]/14 bg-white/6"
        />
        <div
          aria-hidden="true"
          className="mx-3 h-3 rounded-t-[24px] border-t border-x border-[#FFE5D6]/18 bg-white/8"
        />

        <div
          className="relative h-[262px] rounded-[30px] overflow-hidden border border-[#FFE5D6]/24 shadow-2xl flex items-center justify-center"
          style={{
            background: `linear-gradient(160deg, ${rgbaFromHex(skin.glow, 0.55)} 0%, ${rgbaFromHex(skin.accent, 0.25)} 50%, rgba(18,10,25,0.92) 100%)`,
          }}
        >
          {/* Orbit rings & nodes */}
          <div
            aria-hidden="true"
            className="absolute w-[224px] h-[224px] rounded-full border border-[#FFE5D6]/18"
          />
          <div
            aria-hidden="true"
            className="absolute w-[150px] h-[150px] rounded-full border border-[#FFE5D6]/16"
          />

          <div className="relative z-10 w-[92px] h-[92px] rounded-[26px] overflow-hidden border border-[#FFE5D6]/35 shadow-2xl">
            <img
              src={DEFAULT_PERSON_ART}
              alt="LULAMA centre mark"
              className="w-full h-full object-cover"
            />
          </div>

          {ORBIT_ANGLES.map((angle, idx) => {
            const rad = (angle * Math.PI) / 180;
            const x = Math.round(Math.cos(rad) * 102);
            const y = Math.round(Math.sin(rad) * 102);
            const realArt = orbitArtworks[idx];
            return (
              <div
                key={idx}
                style={{ transform: `translate(${x}px, ${y}px)` }}
                className="absolute w-10 h-10 rounded-full overflow-hidden border border-[#FFE5D6]/30 bg-[#1B0F26]/75 backdrop-blur-md shadow-lg flex items-center justify-center text-[#FFF9F6]/75"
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

          {/* Soft bottom vignette fade matching Image 1 */}
          <div
            aria-hidden="true"
            className="pointer-events-none absolute inset-x-0 bottom-0 h-20"
            style={{
              background: `linear-gradient(180deg, transparent 0%, ${skin.tone} 100%)`,
            }}
          />
        </div>
      </div>

      {/* Editorial Copy & Steps */}
      <div className="space-y-4">
        {step === 0 && (
          <div className="text-center">
            <h1 className="font-display text-[36px] leading-[1.06] tracking-[-0.02em] font-semibold text-[#FFF9F6]">
              Let Your Music{' '}
              <span className="font-editorial text-[42px] text-[#FFBE98]">Move</span>
              <span className="block font-light text-[#E5D9F2]/85">for You</span>
            </h1>
            <p className="mt-2.5 text-xs sm:text-sm leading-relaxed text-[#E5D9F2]/75 max-w-xs mx-auto">
              {identity.appName} plays the real audio on your phone and shapes every glow from your covers. Zero cloud, zero noise.
            </p>
          </div>
        )}

        {step === 1 && (
          <div className="space-y-3 text-center">
            <h1 className="font-display text-[34px] leading-[1.06] tracking-[-0.02em] font-semibold text-[#FFF9F6] tabular-nums">
              {tracks.length > 0 ? (
                <>
                  Found {tracks.length.toLocaleString()}{' '}
                  <span className="font-editorial text-[38px] text-[#FFBE98]">
                    song{tracks.length === 1 ? '' : 's'}
                  </span>
                </>
              ) : (
                <>
                  Select your{' '}
                  <span className="font-editorial text-[38px] text-[#FFBE98]">phone</span>{' '}
                  music
                </>
              )}
            </h1>
            <p className="text-xs sm:text-sm text-[#E5D9F2]/75 max-w-xs mx-auto">
              {tracks.length > 0
                ? `${albumCount} albums · ${artistCount} artists · stored offline in your library.`
                : 'Pick MP3, FLAC, WAV, AAC/M4A or OGG files — or select your whole Music folder.'}
            </p>
            <PhoneMusicPickerButtons compact />
            <button
              type="button"
              onClick={() => fileRef.current?.click()}
              className="inline-flex items-center gap-2 text-xs text-[#FFBE98] hover:text-[#FFF9F6] underline underline-offset-4 cursor-pointer"
            >
              <FolderOpen className="w-3.5 h-3.5" /> Add more audio or .lrc files
            </button>
          </div>
        )}

        {step === 2 && (
          <div className="text-center">
            <h1 className="font-display text-[34px] leading-[1.06] tracking-[-0.02em] font-semibold text-[#FFF9F6]">
              What should we{' '}
              <span className="font-editorial text-[38px] text-[#FFBE98]">call</span> you?
            </h1>
            <div className="mt-3.5 text-left">
              <label className="block text-[11px] uppercase tracking-[0.14em] text-[#E5D9F2]/60 mb-1.5">
                Greeting Name (Optional)
              </label>
              <input
                value={nameInput}
                onChange={(e) => setNameInput(e.target.value.slice(0, 24))}
                placeholder="Enter your name"
                className="w-full h-12 px-4 rounded-full bg-white/9 border border-[#FFE5D6]/24 text-[#FFF9F6] text-sm backdrop-blur-md focus:outline-none focus:border-[#FFBE98]"
              />
              <div className="mt-2 text-sm text-[#E5D9F2]/75 text-center">
                Preview: <span className="font-medium text-[#FFF9F6]">Hi,</span>{' '}
                <span className="font-editorial text-lg text-[#FFBE98]">
                  {nameInput.trim() || 'there'}
                </span>
              </div>
            </div>
          </div>
        )}

        {/* Dots */}
        <div className="flex items-center justify-center gap-2" aria-hidden="true">
          {[0, 1, 2].map((i) => (
            <span
              key={i}
              className="h-1.5 rounded-full transition-all duration-300"
              style={{
                width: step === i ? 24 : 6,
                backgroundColor: step === i ? '#FFF8F4' : 'rgba(255,229,214,0.28)',
              }}
            />
          ))}
        </div>

        {/* Primary & Secondary CTAs (Image 1 stacked pill style) */}
        <div className="space-y-2.5">
          {step === 0 && (
            <>
              <LimePillButton
                variant="cream"
                className="w-full h-13 text-sm"
                onClick={() => setStep(1)}
              >
                Continue
              </LimePillButton>
              <LimePillButton
                variant="glass"
                className="w-full h-12 text-sm"
                onClick={completeOnboarding}
              >
                Skip
              </LimePillButton>
            </>
          )}
          {step === 1 && (
            <LimePillButton
              variant="cream"
              className="w-full h-13 text-sm"
              onClick={() => setStep(2)}
            >
              Continue
            </LimePillButton>
          )}
          {step === 2 && (
            <div className="flex items-center gap-2.5">
              <GlassCircleButton size={52} onClick={() => setStep(1)} aria-label="Back">
                <Sparkles className="w-5 h-5" />
              </GlassCircleButton>
              <LimePillButton
                variant="cream"
                className="flex-1 h-13 text-sm"
                onClick={handleFinish}
              >
                Start listening
              </LimePillButton>
            </div>
          )}
        </div>
      </div>
    </div>
  );
};
