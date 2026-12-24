'use client'

import { type CSSProperties, type MouseEvent, useEffect, useRef, useState } from 'react'
import { base } from '../../base'
import { play, prefersStill } from '../play'
import css from './Demo.module.css'
import { isMuteTap, STEPS, toggleMute } from './pad'

const FILM_SECONDS = 30

interface EdgeProps {
  name: string
  side: 'top' | 'left' | 'right'
  value: number
  max: number
  step?: number
  inviting?: boolean
  onSlide: (value: number) => void
  onLift?: () => void
}

function Edge({ name, side, value, max, step = 1, inviting = false, onSlide, onLift }: EdgeProps) {
  return (
    <label className={`${css.edge} ${css[side]} ${inviting ? css.inviting : ''}`} style={{ '--p': value / max } as CSSProperties}>
      <span className={css.label}>{name}</span>
      <input
        type="range"
        min={0}
        max={max}
        step={step}
        value={value}
        autoComplete="off"
        onChange={(event) => onSlide(event.currentTarget.valueAsNumber)}
        onPointerUp={onLift}
      />
      <i key={value} className={css.ring} />
    </label>
  )
}

export function Demo() {
  const film = useRef<HTMLVideoElement>(null)
  const lastTap = useRef(-Infinity)
  const restore = useRef(STEPS / 2)
  const [volume, setVolume] = useState(0)
  const [brightness, setBrightness] = useState(STEPS)
  const [time, setTime] = useState(0)
  const [paused, setPaused] = useState(true)
  const [hud, setHud] = useState<'volume' | 'brightness' | null>(null)

  useEffect(() => {
    if (film.current && !prefersStill()) void play(film.current)
  }, [])

  function soundOut(value: number) {
    if (!film.current) return
    const playing = !film.current.paused
    film.current.volume = value / STEPS
    // iOS ignores volume, so silence has to come from muted.
    film.current.muted = value === 0
    // Browsers pause a film that gains sound without a finished gesture.
    if (playing) void play(film.current)
  }

  function slideVolume(value: number) {
    setVolume(value)
    setHud('volume')
    soundOut(value)
  }

  function slideBrightness(value: number) {
    setBrightness(value)
    setHud('brightness')
  }

  function seek(value: number) {
    setTime(value)
    if (film.current) film.current.currentTime = value
  }

  function tapCorner(event: MouseEvent) {
    if (!isMuteTap(event.detail, event.timeStamp, lastTap.current)) {
      lastTap.current = event.timeStamp
      return
    }
    lastTap.current = -Infinity
    const next = toggleMute(volume, restore.current)
    restore.current = next.restore
    slideVolume(next.volume)
  }

  function tapBottom() {
    if (!film.current) return
    if (film.current.paused) void play(film.current)
    else film.current.pause()
  }

  const level = hud === 'brightness' ? brightness : volume

  return (
    <div className={css.rig}>
      <div className={css.screen}>
        <video
          ref={film}
          src={`${base}/trailer.mp4`}
          poster={`${base}/opengraph-image.jpg`}
          muted
          loop
          playsInline
          preload="metadata"
          aria-label="The bezel trailer: each edge and corner of a MacBook trackpad doing its job"
          style={{ filter: `brightness(${0.15 + (0.85 * brightness) / STEPS})` }}
          onTimeUpdate={(event) => setTime(event.currentTarget.currentTime)}
          onPlay={() => setPaused(false)}
          onPause={() => setPaused(true)}
        />
        {hud && (
          <div key={`${hud}${level}`} className={css.hud} style={{ '--p': level / STEPS } as CSSProperties} aria-hidden>
            <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
              {hud === 'brightness' ? (
                <path d="M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8ZM12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.4 1.4M17.6 17.6 19 19M5 19l1.4-1.4M17.6 6.4 19 5" />
              ) : (
                <path d={`M4 9v6h4l5 4V5L8 9H4Z${level > 0 ? 'M17 9a4 4 0 0 1 0 6M19.5 6.5a8 8 0 0 1 0 11' : 'M17 10l4 4M21 10l-4 4'}`} />
              )}
            </svg>
            <span className={css.level} />
          </div>
        )}
      </div>
      <div className={css.pad}>
        <p className={css.hint}>
          this one works.
          <br />
          slide the right edge up for sound.
        </p>
        <Edge name="seek" side="top" value={time} max={FILM_SECONDS} step={0.1} onSlide={seek} />
        <Edge name="brightness" side="left" value={brightness} max={STEPS} onSlide={slideBrightness} />
        <Edge name="volume" side="right" value={volume} max={STEPS} inviting={volume === 0} onSlide={slideVolume} onLift={() => soundOut(volume)} />
        <button type="button" className={css.corner} onClick={tapCorner}>
          <span className={css.label}>double-tap {volume > 0 ? 'to mute' : 'to unmute'}</span>
        </button>
        <button type="button" className={css.bottom} onClick={tapBottom}>
          <span className={css.label}>tap to {paused ? 'play' : 'pause'}</span>
        </button>
      </div>
    </div>
  )
}
