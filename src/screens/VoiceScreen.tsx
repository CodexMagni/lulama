import React, { useMemo, useState } from 'react';
import { Mic, Send, X } from 'lucide-react';
import { GlassCircleButton } from '../components/GlassUI';
import { pickContrastingText, rgbaFromHex } from '../core/atmosphere';
import { useLulama } from '../state/LulamaContext';

const BASE_CHIPS = [
  'next',
  'back',
  'pause',
  'volume 50',
  'shuffle on',
  'forward 30 seconds',
  'sleep in 20 minutes',
  'bass up',
];

export const VoiceScreen: React.FC = () => {
  const { tracks, executeVoiceTranscript, voiceHistory, goBack, skin, identity } =
    useLulama();

  const [listening, setListening] = useState(false);
  const [transcript, setTranscript] = useState<string | null>(null);
  const [feedback, setFeedback] = useState<{ ok: boolean; text: string } | null>(null);
  const [manualInput, setManualInput] = useState('');

  const accentInk = pickContrastingText(skin.accent);

  const tryChips = useMemo(() => {
    const firstArtist = tracks.find(
      (t) => t.artist && t.artist !== 'Unknown artist' && t.artist !== 'Local File',
    )?.artist;
    return firstArtist ? [...BASE_CHIPS, `play artist ${firstArtist}`] : BASE_CHIPS;
  }, [tracks]);

  const runPhrase = (phrase: string) => {
    setTranscript(phrase);
    const res = executeVoiceTranscript(phrase);
    setFeedback({ ok: res.ok, text: res.feedback });
  };

  const handleMicPress = () => {
    if (listening) {
      setListening(false);
      return;
    }

    type BrowserSpeechRec = {
      lang: string;
      interimResults: boolean;
      maxAlternatives: number;
      onresult: ((e: { results: ArrayLike<ArrayLike<{ transcript: string }>> }) => void) | null;
      onerror: (() => void) | null;
      onend: (() => void) | null;
      start: () => void;
    };

    const win = window as unknown as {
      SpeechRecognition?: new () => BrowserSpeechRec;
      webkitSpeechRecognition?: new () => BrowserSpeechRec;
    };
    const SpeechRec = win.SpeechRecognition || win.webkitSpeechRecognition;

    if (!SpeechRec) {
      setFeedback({
        ok: false,
        text: 'Microphone speech recognition unavailable in this browser — type or tap a command below',
      });
      return;
    }

    try {
      const rec = new SpeechRec();
      rec.lang = 'en-US';
      rec.interimResults = false;
      rec.maxAlternatives = 1;
      setListening(true);
      rec.onresult = (event) => {
        const spoken = event.results[0]?.[0]?.transcript ?? '';
        setListening(false);
        if (spoken) runPhrase(spoken);
      };
      rec.onerror = () => {
        setListening(false);
        setFeedback({ ok: false, text: 'Could not hear speech — try again' });
      };
      rec.onend = () => {
        setListening(false);
      };
      rec.start();
    } catch {
      setListening(false);
    }
  };

  return (
    <div className="flex-1 flex flex-col min-h-0 overflow-y-auto px-5 pt-4 pb-6">
      <header className="flex items-center justify-between">
        <GlassCircleButton size={42} aria-label="Close voice control" onClick={goBack}>
          <X className="w-5 h-5" />
        </GlassCircleButton>
        <span className="text-base font-medium text-white">Voice</span>
        <div className="w-[42px]" />
      </header>

      <div className="mt-5 text-center">
        <div className="text-[11px] uppercase tracking-[0.2em] text-white/60">
          {listening ? 'LISTENING' : 'TAP THE MIC AND SPEAK'}
        </div>

        {/* 104px Mic + 2 Pulse Rings */}
        <div className="relative mx-auto my-6 w-44 h-44 flex items-center justify-center">
          <span
            aria-hidden="true"
            className={`absolute inset-2 rounded-full border border-white/15 ${
              listening ? 'animate-pulse-ring' : ''
            }`}
          />
          <span
            aria-hidden="true"
            className="absolute inset-6 rounded-full border border-white/18"
          />
          <button
            type="button"
            aria-label={listening ? 'Stop listening' : 'Tap mic to speak'}
            onClick={handleMicPress}
            style={
              listening
                ? {
                    backgroundColor: skin.accent,
                    color: accentInk,
                    boxShadow: `0 0 42px ${rgbaFromHex(skin.accent, 0.55)}`,
                  }
                : {
                    backgroundColor: 'rgba(255,255,255,0.12)',
                    color: '#FFFFFF',
                    border: '1px solid rgba(255,255,255,0.34)',
                  }
            }
            className="relative z-10 w-[104px] h-[104px] rounded-full flex items-center justify-center backdrop-blur-lg transition-all duration-200 active:scale-95 cursor-pointer"
          >
            <Mic className="w-9 h-9" />
          </button>
        </div>

        {transcript && (
          <div className="font-display text-[28px] font-semibold text-white leading-tight">
            &ldquo;{transcript}&rdquo;
          </div>
        )}

        {feedback && (
          <div className="mt-3 flex justify-center">
            <div
              style={
                feedback.ok
                  ? { backgroundColor: skin.accent, color: accentInk }
                  : {
                      backgroundColor: 'rgba(255,107,107,0.14)',
                      color: '#FF8A8A',
                      border: '1px solid rgba(255,120,120,0.45)',
                    }
              }
              className="px-4 py-1.5 rounded-full text-xs font-semibold max-w-xs"
            >
              {feedback.text}
            </div>
          </div>
        )}
      </div>

      {/* Type command fallback */}
      <form
        onSubmit={(e) => {
          e.preventDefault();
          if (manualInput.trim()) {
            runPhrase(manualInput.trim());
            setManualInput('');
          }
        }}
        className="mt-5 flex items-center gap-2"
      >
        <input
          value={manualInput}
          onChange={(e) => setManualInput(e.target.value)}
          placeholder="Or type a command (e.g. forward 30 seconds)"
          aria-label="Test voice command text"
          className="flex-1 h-10 px-3.5 rounded-full bg-white/8 border border-white/20 text-xs text-white placeholder:text-white/45 focus:outline-none"
        />
        <button
          type="submit"
          aria-label="Run voice command"
          className="w-10 h-10 rounded-full bg-white/12 border border-white/25 flex items-center justify-center text-white cursor-pointer"
        >
          <Send className="w-4 h-4" />
        </button>
      </form>

      {/* Try Saying Chips */}
      <div className="mt-6">
        <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2.5">
          TRY SAYING · TAP TO TEST
        </h2>
        <div className="flex flex-wrap gap-2">
          {tryChips.map((phrase) => (
            <button
              key={phrase}
              type="button"
              onClick={() => runPhrase(phrase)}
              className="h-9 px-3.5 rounded-full bg-white/8 border border-white/22 text-xs text-white hover:bg-white/15 cursor-pointer"
            >
              {phrase}
            </button>
          ))}
        </div>
      </div>

      {/* Last Commands */}
      {voiceHistory.length > 0 && (
        <div className="mt-6">
          <h2 className="text-[11px] uppercase tracking-[0.14em] text-white/55 mb-2">
            LAST COMMANDS
          </h2>
          <div className="divide-y divide-white/8">
            {voiceHistory.slice(0, 5).map((item) => (
              <div
                key={item.id}
                className="py-2.5 flex items-center justify-between gap-3 text-xs"
              >
                <span className="text-white/80 truncate">&ldquo;{item.transcript}&rdquo;</span>
                <span className={item.ok ? 'text-white font-medium' : 'text-rose-300'}>
                  {item.result}
                </span>
              </div>
            ))}
          </div>
        </div>
      )}

      <p className="mt-auto pt-4 text-center text-[11px] text-white/50">
        Uses your phone&apos;s own speech recogniser. {identity.appName} matches commands with simple rules, no AI.
      </p>
    </div>
  );
};
