import React, { useRef, useState } from 'react';

interface SlideToUnlockProps {
  label: string;
  lightSurface?: boolean;
  onUnlock: () => void;
}

/**
 * Physical Slide-to-Unlock pill control (always enabled by default in Keynap).
 * Operates strictly via mouse/pointer so the keyboard stays 100% locked while wiping.
 */
export const SlideToUnlock: React.FC<SlideToUnlockProps> = ({
  label,
  lightSurface = false,
  onUnlock,
}) => {
  const trackRef = useRef<HTMLDivElement>(null);
  const [dragging, setDragging] = useState(false);
  const [progress, setProgress] = useState(0);
  const unlockedRef = useRef(false);

  const THUMB_SIZE = 44;
  const PADDING = 4;

  const updateFromClientX = (clientX: number) => {
    const track = trackRef.current;
    if (!track || unlockedRef.current) return;
    const rect = track.getBoundingClientRect();
    const maxTravel = Math.max(1, rect.width - THUMB_SIZE - PADDING * 2);
    const raw = (clientX - rect.left - PADDING - THUMB_SIZE / 2) / maxTravel;
    const clamped = Math.max(0, Math.min(1, raw));
    setProgress(clamped);
    if (clamped >= 0.94) {
      unlockedRef.current = true;
      setDragging(false);
      setProgress(1);
      onUnlock();
    }
  };

  const onPointerDown = (e: React.PointerEvent) => {
    e.currentTarget.setPointerCapture(e.pointerId);
    unlockedRef.current = false;
    setDragging(true);
    updateFromClientX(e.clientX);
  };

  const onPointerMove = (e: React.PointerEvent) => {
    if (!dragging) return;
    updateFromClientX(e.clientX);
  };

  const onPointerEnd = () => {
    if (!unlockedRef.current) {
      setDragging(false);
      setProgress(0);
    }
  };

  const trackWidth = trackRef.current?.clientWidth ?? 272;
  const maxTravel = Math.max(1, trackWidth - THUMB_SIZE - PADDING * 2);
  const translateX = progress * maxTravel;

  return (
    <div
      ref={trackRef}
      className={`kn-slide-track ${lightSurface ? 'is-light' : ''}`}
      onPointerDown={onPointerDown}
      onPointerMove={onPointerMove}
      onPointerUp={onPointerEnd}
      onPointerCancel={onPointerEnd}
      role="slider"
      aria-label={label}
      aria-valuemin={0}
      aria-valuemax={100}
      aria-valuenow={Math.round(progress * 100)}
    >
      <div
        className="kn-slide-fill"
        style={{ width: `${Math.max(THUMB_SIZE + PADDING * 2, translateX + THUMB_SIZE + PADDING * 2)}px` }}
      />
      <span className="kn-slide-label" style={{ opacity: Math.max(0.15, 1 - progress * 1.4) }}>
        {label}
      </span>
      <div
        className={`kn-slide-thumb ${dragging ? 'is-dragging' : ''}`}
        style={{ transform: `translateX(${translateX}px)` }}
      >
        <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round">
          <path d="M5 12h14" />
          <path d="m13 6 6 6-6 6" />
        </svg>
      </div>
    </div>
  );
};
