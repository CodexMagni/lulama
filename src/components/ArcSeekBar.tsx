import React, { useCallback, useRef, useState } from 'react';
import { formatDuration } from '../core/durationFormat';

interface ArcSeekBarProps {
  positionSec: number;
  durationSec: number;
  accentColor: string;
  onSeek: (sec: number) => void;
  size?: number;
}

/**
 * Interactive circular arc seek bar under the 180px disc (Day 09 Vinyl Arc).
 * Sweeps around the lower arc from 162° (left-bottom) through 90° (bottom) to 18° (right-bottom).
 */
export const ArcSeekBar: React.FC<ArcSeekBarProps> = ({
  positionSec,
  durationSec,
  accentColor,
  onSeek,
  size = 270,
}) => {
  const svgRef = useRef<SVGSVGElement | null>(null);
  const [draggingSec, setDraggingSec] = useState<number | null>(null);

  const safeDur = Math.max(1, durationSec);
  const activeSec = draggingSec ?? positionSec;
  const progress = Math.max(0, Math.min(1, activeSec / safeDur));

  const cx = size / 2;
  const cy = size / 2;
  const r = size / 2 - 16;

  // Sweep from 165 deg (left) counter-clockwise through 90 deg (bottom) to 15 deg (right)
  const startDeg = 165;
  const endDeg = 15;
  const totalSweep = startDeg - endDeg; // 150 degrees

  const polar = (deg: number) => {
    const rad = (deg * Math.PI) / 180;
    return {
      x: cx + r * Math.cos(rad),
      y: cy + r * Math.sin(rad),
    };
  };

  const pStart = polar(startDeg);
  const pEnd = polar(endDeg);
  const currentDeg = startDeg - progress * totalSweep;
  const pKnob = polar(currentDeg);

  const trackPath = `M ${pStart.x} ${pStart.y} A ${r} ${r} 0 0 0 ${pEnd.x} ${pEnd.y}`;
  const progressPath = `M ${pStart.x} ${pStart.y} A ${r} ${r} 0 0 0 ${pKnob.x} ${pKnob.y}`;

  const computeSecFromPointer = useCallback(
    (clientX: number, clientY: number) => {
      const svg = svgRef.current;
      if (!svg) return positionSec;
      const rect = svg.getBoundingClientRect();
      const dx = clientX - (rect.left + rect.width / 2);
      const dy = clientY - (rect.top + rect.height / 2);
      let deg = (Math.atan2(dy, dx) * 180) / Math.PI;
      if (deg < 0) deg += 360;
      // Map [165..15] through 90
      const clampedDeg = Math.max(endDeg, Math.min(startDeg, deg > 270 ? endDeg : deg));
      const ratio = (startDeg - clampedDeg) / totalSweep;
      return Math.round(Math.max(0, Math.min(1, ratio)) * safeDur);
    },
    [positionSec, safeDur, totalSweep],
  );

  return (
    <div className="relative select-none" style={{ width: size, height: size }}>
      <svg
        ref={svgRef}
        width={size}
        height={size}
        viewBox={`0 0 ${size} ${size}`}
        role="slider"
        aria-label="Seek track position"
        aria-valuemin={0}
        aria-valuemax={safeDur}
        aria-valuenow={Math.round(activeSec)}
        tabIndex={0}
        onKeyDown={(e) => {
          if (e.key === 'ArrowRight') onSeek(Math.min(safeDur - 1, positionSec + 5));
          if (e.key === 'ArrowLeft') onSeek(Math.max(0, positionSec - 5));
        }}
        onPointerDown={(e) => {
          (e.currentTarget as Element).setPointerCapture(e.pointerId);
          const sec = computeSecFromPointer(e.clientX, e.clientY);
          setDraggingSec(sec);
        }}
        onPointerMove={(e) => {
          if (draggingSec === null) return;
          setDraggingSec(computeSecFromPointer(e.clientX, e.clientY));
        }}
        onPointerUp={(e) => {
          if (draggingSec === null) return;
          const finalSec = computeSecFromPointer(e.clientX, e.clientY);
          setDraggingSec(null);
          onSeek(finalSec);
        }}
        className="touch-none cursor-pointer"
      >
        <path
          d={trackPath}
          fill="none"
          stroke="rgba(255,255,255,0.22)"
          strokeWidth={3.5}
          strokeLinecap="round"
        />
        {progress > 0.005 && (
          <path
            d={progressPath}
            fill="none"
            stroke={accentColor}
            strokeWidth={4}
            strokeLinecap="round"
          />
        )}
        <circle
          cx={pKnob.x}
          cy={pKnob.y}
          r={8}
          fill="#030407"
          stroke={accentColor}
          strokeWidth={3.5}
        />
      </svg>

      {draggingSec !== null && (
        <div
          className="absolute left-1/2 -translate-x-1/2 bottom-1 px-3 py-1 rounded-full text-xs font-semibold tabular-nums shadow-lg"
          style={{ backgroundColor: accentColor, color: '#030407' }}
        >
          {formatDuration(draggingSec)}
        </div>
      )}
    </div>
  );
};
