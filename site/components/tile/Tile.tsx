'use client'

import { useEffect, useRef, useState } from 'react'
import { base } from '../../base'
import { play, prefersStill } from '../play'
import css from './Tile.module.css'

interface TileProps {
  name: string
  alt: string
  size?: 'half' | 'third' | 'full'
}

export function Tile({ name, alt, size = 'half' }: TileProps) {
  const film = useRef<HTMLVideoElement>(null)
  const [playing, setPlaying] = useState(false)

  useEffect(() => {
    const clip = film.current
    if (!clip || prefersStill()) return
    const observer = new IntersectionObserver(([entry]) => {
      if (!entry?.isIntersecting) return
      observer.disconnect()
      void play(clip)
    }, { threshold: 0.4 })
    observer.observe(clip)
    return () => observer.disconnect()
  }, [])

  return (
    <div className={`${css.tile} ${css[size]}`} onPointerEnter={() => { if (film.current && !prefersStill()) void play(film.current) }}>
      <img src={`${base}/stills/${name}.webp`} alt={alt} width={1600} height={900} loading="lazy" />
      <video
        ref={film}
        className={playing ? css.playing : undefined}
        src={`${base}/clips/${name}.mp4`}
        muted
        playsInline
        preload="none"
        aria-hidden
        tabIndex={-1}
        onPlaying={() => setPlaying(true)}
        onEnded={() => setPlaying(false)}
      />
    </div>
  )
}
