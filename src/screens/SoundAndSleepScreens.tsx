import React, { useState } from 'react';
import { ChevronLeft, Moon } from 'lucide-react';
import { GlassCircleButton, GlassSwitch, LimePillButton } from '../components/GlassUI';
import { pickContrastingText } from '../core/atmosphere';
import { formatStopAtTime } from '../core/sleepTimer';
import { EQ_BAND_LABELS, EQ_PRESETS } from '../data/eqPresets';
import { useLulama } from '../state/LulamaContext';

export const EqualiserScreen: React.FC = () => {
  const {
    eqEnabled,
    setEqEnabled,
    eqPresetId,
    bassDb,
    eqBands,
    applyEqPreset,
    setBassDb,
    setEqBand,
    goBack,
    skin,
  } = useLulama();

  const accentInk = pickContrastingText(skin.accent);
  const bassRatio = Math.max(0, Math.min(1, bassDb / 12));
  const arcRadius = 86;
  const startDeg = 135;
  const totalSweep = 270;
  const polar = (deg: number) => {
    const rad = (deg * Math.PI) / 180;
    return {
      x: 100 + arcRadius * Math.cos(rad),
      y: 100 + arcRadius * Math.sin(rad),
    };
  };
  const pStart = polar(startDeg);
  const pEnd = polar(startDeg + totalSweep);
  const pCurrent = polar(startDeg + bassRatio * totalSweep);
  const trackArc = `M ${pStart.x} ${pStart.y} A ${arcRadius} ${arcRadius} 0 1 1 ${pEnd.x} ${pEnd.y}`;
  const largeArc = bassRatio * totalSweep > 180 ? 1 : 0;
  const fillArc = `M ${pStart.x} ${pStart.y} A ${arcRadius} ${arcRadius} 0 ${largeArc} 1 ${pCurrent.x} ${pCurrent.y}`;

  return (
    <div className="flex-1 flex flex-col min-h-0 overflow-y-auto px-5 pt-4 pb-6">
      <header className="flex items-center justify-between">
        <GlassCircleButton size={42} aria-label="Back" onClick={goBack}>
          <ChevronLeft className="w-5 h-5" />
        </GlassCircleButton>
        <span className="text-base font-medium text-white">Sound</span>
        <GlassSwitch
          checked={eqEnabled}
          onChange={setEqEnabled}
          label="Toggle Equaliser"
        />
      </header>

      {/* Bass Dial (200px) */}
      <div className="mt-5 flex flex-col items-center">
        <div className="relative w-[200px] h-[200px] flex items-center justify-center">
          <svg width="200" height="200" viewBox="0 0 200 200">
            <path
              d={trackArc}
              fill="none"
              stroke="rgba(255,255,255,0.16)"
              strokeWidth="10"
              strokeLinecap="round"
            />
            {bassDb > 0 && (
              <path
                d={fillArc}
                fill="none"
                stroke={eqEnabled ? skin.accent : 'rgba(255,255,255,0.4)'}
                strokeWidth="10"
                strokeLinecap="round"
              />
            )}
          </svg>
          <div className="absolute w-[140px] h-[140px] rounded-full bg-white/8 border border-white/25 backdrop-blur-md flex flex-col items-center justify-center">
            <span className="font-display text-[40px] font-semibold text-white tabular-nums leading-none">
              +{bassDb}
            </span>
            <span className="mt-1 text-[10px] uppercase tracking-[0.16em] text-white/65">
              BASS dB
            </span>
          </div>
        </div>

        <label className="w-full max-w-xs mt-2 text-center">
          <span className="block text-xs text-white/65 mb-2">
            Drag to boost bass (0 to +12 dB)
          </span>
          <input
            type="range"
            min={0}
            max={12}
            step={1}
            value={bassDb}
            onChange={(e) => setBassDb(Number(e.target.value))}
            aria-label="Bass boost level in dB"
            className="w-full accent-[#D4FF24] cursor-pointer"
          />
        </label>
      </div>

      {/* 5-Band EQ Panel */}
      <div className="mt-5 p-4 rounded-[26px] bg-white/6 border border-white/18 backdrop-blur-md grid grid-cols-5 gap-2">
        {EQ_BAND_LABELS.map((freq, idx) => {
          const val = eqBands[idx];
          return (
            <div key={freq} className="flex flex-col items-center gap-2">
              <span className="text-[11px] tabular-nums text-white/75">
                {val > 0 ? `+${val}` : val}
              </span>
              <input
                type="range"
                min={-12}
                max={12}
                step={1}
                value={val}
                aria-label={`${freq} Hz band`}
                onChange={(e) => setEqBand(idx, Number(e.target.value))}
                style={{ writingMode: 'vertical-lr', direction: 'rtl' }}
                className="h-28 w-6 accent-[#D4FF24] cursor-pointer"
              />
              <span className="text-[11px] text-white/60">{freq}</span>
            </div>
          );
        })}
      </div>

      {/* Presets */}
      <div className="mt-5">
        <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2.5">
          PRESETS
        </h2>
        <div className="flex flex-wrap gap-2">
          {EQ_PRESETS.map((p) => {
            const active = eqPresetId === p.id;
            return (
              <button
                key={p.id}
                type="button"
                onClick={() => applyEqPreset(p.id)}
                style={
                  active
                    ? { backgroundColor: skin.accent, color: accentInk }
                    : {
                        backgroundColor: 'rgba(255,255,255,0.08)',
                        color: '#FFFFFF',
                        border: '1px solid rgba(255,255,255,0.22)',
                      }
                }
                className="h-9 px-4 rounded-full text-xs font-medium cursor-pointer transition-colors"
              >
                {p.name}
              </button>
            );
          })}
        </div>
      </div>

      <p className="mt-5 text-center text-[11px] text-white/50">
        Changes the real Web Audio BiquadFilter pipeline live in preview (and Android Equalizer + iOS AVAudioUnitEQ in native builds).
      </p>
    </div>
  );
};

export const SleepTimerScreen: React.FC = () => {
  const {
    sleepTimer,
    startSleepTimer,
    cancelSleepTimer,
    setSleepFade,
    goBack,
    skin,
  } = useLulama();

  const [selected, setSelected] = useState<number | 'end-of-song'>(
    sleepTimer.mode === 'end-of-song' ? 'end-of-song' : sleepTimer.selectedMinutes,
  );

  const accentInk = pickContrastingText(skin.accent);
  const displayMins = sleepTimer.active
    ? Math.ceil(sleepTimer.remainingSec / 60)
    : selected === 'end-of-song'
      ? 4
      : selected;
  const progress = sleepTimer.active
    ? Math.max(0, Math.min(1, sleepTimer.remainingSec / Math.max(1, sleepTimer.totalSec)))
    : 0.38;

  const r = 112;
  const circ = 2 * Math.PI * r;
  const options: Array<{ label: string; value: number | 'end-of-song' }> = [
    { label: '15 min', value: 15 },
    { label: '30 min', value: 30 },
    { label: '45 min', value: 45 },
    { label: '60 min', value: 60 },
    { label: '90 min', value: 90 },
    { label: 'End of song', value: 'end-of-song' },
  ];

  return (
    <div className="flex-1 flex flex-col min-h-0 justify-between overflow-y-auto px-5 pt-4 pb-6">
      <header className="flex items-center justify-between">
        <GlassCircleButton size={42} aria-label="Back" onClick={goBack}>
          <ChevronLeft className="w-5 h-5" />
        </GlassCircleButton>
        <span className="text-base font-medium text-white">Sleep timer</span>
        <div className="w-[42px]" />
      </header>

      {/* 260px Ring */}
      <div className="my-4 flex flex-col items-center">
        <div className="relative w-[250px] h-[250px] flex items-center justify-center">
          <svg className="w-[250px] h-[250px] -rotate-90" viewBox="0 0 250 250">
            <circle
              cx="125"
              cy="125"
              r={r}
              fill="none"
              stroke="rgba(255,255,255,0.14)"
              strokeWidth="4"
            />
            <circle
              cx="125"
              cy="125"
              r={r}
              fill="none"
              stroke={skin.accent}
              strokeWidth="4"
              strokeLinecap="round"
              strokeDasharray={circ}
              strokeDashoffset={circ * (1 - progress)}
            />
          </svg>
          <div className="absolute w-[198px] h-[198px] rounded-full bg-white/7 border border-white/22 backdrop-blur-md flex flex-col items-center justify-center text-center px-4">
            <Moon className="w-5 h-5 text-white/75 mb-1" />
            <div className="font-display text-[56px] font-extralight leading-none text-white tabular-nums">
              {selected === 'end-of-song' && !sleepTimer.active ? 'End' : displayMins}
            </div>
            <div className="mt-1.5 text-xs text-white/65 tabular-nums">
              {selected === 'end-of-song'
                ? 'stops after current track'
                : `minutes · stops at ${formatStopAtTime(displayMins)}`}
            </div>
          </div>
        </div>
      </div>

      {/* Options + Switch + CTA */}
      <div className="space-y-4">
        <div className="grid grid-cols-3 gap-2.5">
          {options.map((opt) => {
            const active = selected === opt.value;
            return (
              <button
                key={opt.label}
                type="button"
                onClick={() => setSelected(opt.value)}
                style={
                  active
                    ? { backgroundColor: skin.accent, color: accentInk }
                    : {
                        backgroundColor: 'rgba(255,255,255,0.08)',
                        color: '#FFFFFF',
                        border: '1px solid rgba(255,255,255,0.22)',
                      }
                }
                className="h-12 rounded-full text-xs font-medium cursor-pointer transition-colors"
              >
                {opt.label}
              </button>
            );
          })}
        </div>

        <div className="h-14 px-4 rounded-2xl bg-white/7 border border-white/18 flex items-center justify-between">
          <span className="text-sm text-white">Fade out over the last 10 seconds</span>
          <GlassSwitch
            checked={sleepTimer.fadeLast10Sec}
            onChange={setSleepFade}
            label="Fade out over the last 10 seconds"
          />
        </div>

        {sleepTimer.active ? (
          <LimePillButton
            variant="glass"
            className="w-full h-14 text-base"
            onClick={cancelSleepTimer}
          >
            Cancel timer
          </LimePillButton>
        ) : (
          <LimePillButton
            className="w-full h-14 text-base"
            onClick={() =>
              startSleepTimer(
                selected === 'end-of-song' ? 'end-of-song' : 'minutes',
                selected === 'end-of-song' ? 5 : selected,
              )
            }
          >
            Start timer
          </LimePillButton>
        )}
      </div>
    </div>
  );
};
