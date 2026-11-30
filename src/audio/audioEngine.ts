import { EQ_BAND_FREQS } from '../data/eqPresets';
import type { Track } from '../types/lulama';

export class LulamaAudioEngine {
  private ctx: AudioContext | null = null;
  private eqFilters: BiquadFilterNode[] = [];
  private bassShelf: BiquadFilterNode | null = null;
  private compressor: DynamicsCompressorNode | null = null;
  private masterGain: GainNode | null = null;
  private analyser: AnalyserNode | null = null;
  private analyserData: Uint8Array<ArrayBuffer> | null = null;

  private audioEl: HTMLAudioElement | null = null;
  private mediaSource: MediaElementAudioSourceNode | null = null;

  private currentTrack: Track | null = null;
  private isPlaying = false;

  private eqEnabled = true;
  private bassDb = 9;
  private bands: [number, number, number, number, number] = [9, 5, 0, 0, 1];
  private volume = 0.82;
  private muted = false;

  private ensureContext(): AudioContext | null {
    if (typeof window === 'undefined') return null;
    if (this.ctx) {
      if (this.ctx.state === 'suspended') {
        void this.ctx.resume().catch(() => {});
      }
      return this.ctx;
    }

    const AudioCtx =
      window.AudioContext ||
      (window as unknown as { webkitAudioContext?: typeof AudioContext })
        .webkitAudioContext;
    if (!AudioCtx) return null;

    const ctx = new AudioCtx();
    this.ctx = ctx;

    // 5-band Equalizer + Bass low-shelf + Clip-guard compressor -> Master Gain
    const bassShelf = ctx.createBiquadFilter();
    bassShelf.type = 'lowshelf';
    bassShelf.frequency.value = 95;
    this.bassShelf = bassShelf;

    const filters = EQ_BAND_FREQS.map((freq, idx) => {
      const f = ctx.createBiquadFilter();
      f.type = idx === 0 ? 'lowshelf' : idx === 4 ? 'highshelf' : 'peaking';
      f.frequency.value = freq;
      f.Q.value = 1.1;
      return f;
    });
    this.eqFilters = filters;

    const compressor = ctx.createDynamicsCompressor();
    compressor.threshold.value = -10;
    compressor.knee.value = 18;
    compressor.ratio.value = 4;
    compressor.attack.value = 0.005;
    compressor.release.value = 0.15;
    this.compressor = compressor;

    const masterGain = ctx.createGain();
    this.masterGain = masterGain;

    const analyser = ctx.createAnalyser();
    analyser.fftSize = 64;
    this.analyser = analyser;
    this.analyserData = new Uint8Array(new ArrayBuffer(analyser.frequencyBinCount));

    let node: AudioNode = bassShelf;
    for (const f of filters) {
      node.connect(f);
      node = f;
    }
    node.connect(compressor);
    compressor.connect(masterGain);
    masterGain.connect(analyser);
    analyser.connect(ctx.destination);

    this.applyEffects();
    this.applyGain();
    return ctx;
  }

  public setEq(
    enabled: boolean,
    bassDb: number,
    bands: [number, number, number, number, number],
  ): void {
    this.eqEnabled = enabled;
    this.bassDb = bassDb;
    this.bands = [...bands] as [number, number, number, number, number];
    this.applyEffects();
  }

  public setVolume(volume: number, muted: boolean): void {
    this.volume = Math.max(0, Math.min(1, volume));
    this.muted = muted;
    this.applyGain();
  }

  private applyEffects(): void {
    if (!this.ctx || !this.bassShelf) return;
    const now = this.ctx.currentTime;
    const shelfGain = this.eqEnabled ? Math.max(0, Math.min(12, this.bassDb)) * 0.5 : 0;
    this.bassShelf.gain.setTargetAtTime(shelfGain, now, 0.03);
    this.eqFilters.forEach((f, idx) => {
      const target = this.eqEnabled ? this.bands[idx] : 0;
      f.gain.setTargetAtTime(target, now, 0.03);
    });
  }

  private applyGain(): void {
    const target = this.muted ? 0 : this.volume;
    if (this.masterGain && this.ctx) {
      this.masterGain.gain.setTargetAtTime(target, this.ctx.currentTime, 0.03);
    }
    if (this.audioEl) {
      this.audioEl.volume = target;
      this.audioEl.muted = this.muted;
    }
  }

  public startTrack(
    track: Track,
    positionSec: number,
    onNaturalTimeUpdate?: (sec: number) => void,
    onEnded?: () => void,
    onDurationKnown?: (durationSec: number) => void,
  ): void {
    this.currentTrack = track;
    if (!track.audioUrl || typeof Audio === 'undefined') {
      this.isPlaying = false;
      return;
    }

    this.isPlaying = true;
    const ctx = this.ensureContext();

    if (!this.audioEl) {
      this.audioEl = new Audio();
      this.audioEl.crossOrigin = 'anonymous';
      if (ctx && this.bassShelf) {
        try {
          this.mediaSource = ctx.createMediaElementSource(this.audioEl);
          this.mediaSource.connect(this.bassShelf);
        } catch {
          // Element remains directly playable if source cannot attach
        }
      }
    }

    this.audioEl.src = track.audioUrl;
    this.audioEl.currentTime = Math.max(0, positionSec);
    this.applyGain();

    this.audioEl.onloadedmetadata = () => {
      if (
        this.audioEl &&
        Number.isFinite(this.audioEl.duration) &&
        this.audioEl.duration > 0 &&
        onDurationKnown
      ) {
        onDurationKnown(Math.round(this.audioEl.duration));
      }
    };
    this.audioEl.ontimeupdate = () => {
      if (this.audioEl && onNaturalTimeUpdate) {
        onNaturalTimeUpdate(this.audioEl.currentTime);
      }
    };
    this.audioEl.onended = () => {
      this.isPlaying = false;
      if (onEnded) onEnded();
    };
    void this.audioEl.play().catch(() => {
      this.isPlaying = false;
    });
  }

  public pause(): void {
    this.isPlaying = false;
    if (this.audioEl) {
      this.audioEl.pause();
    }
  }

  public resume(
    track: Track,
    positionSec: number,
    onNaturalTimeUpdate?: (sec: number) => void,
    onEnded?: () => void,
    onDurationKnown?: (durationSec: number) => void,
  ): void {
    if (!track.audioUrl || typeof Audio === 'undefined') {
      this.isPlaying = false;
      return;
    }

    if (!this.audioEl || this.audioEl.src !== track.audioUrl) {
      this.startTrack(track, positionSec, onNaturalTimeUpdate, onEnded, onDurationKnown);
      return;
    }

    this.ensureContext();
    this.isPlaying = true;
    if (Math.abs(this.audioEl.currentTime - positionSec) > 1.2) {
      this.audioEl.currentTime = Math.max(0, positionSec);
    }
    void this.audioEl.play().catch(() => {
      this.isPlaying = false;
    });
  }

  public seek(positionSec: number): void {
    if (this.audioEl && this.currentTrack?.audioUrl) {
      this.audioEl.currentTime = Math.max(0, positionSec);
    }
  }

  public getLiveBars(): [number, number, number, number] {
    if (!this.isPlaying) return [0.22, 0.22, 0.22, 0.22];
    if (this.analyser && this.analyserData) {
      this.analyser.getByteFrequencyData(this.analyserData);
      const b0 = Math.max(0.24, (this.analyserData[1] || 50) / 255);
      const b1 = Math.max(0.28, (this.analyserData[3] || 75) / 255);
      const b2 = Math.max(0.26, (this.analyserData[6] || 65) / 255);
      const b3 = Math.max(0.2, (this.analyserData[10] || 45) / 255);
      return [b0, b1, b2, b3];
    }
    return [0.45, 0.82, 0.62, 0.38];
  }
}

export const audioEngine = new LulamaAudioEngine();
