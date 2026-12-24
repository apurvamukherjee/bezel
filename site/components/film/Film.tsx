'use client'

import { base } from '../../base'
import { vars } from '../../lib/dom'
import { useController } from '../../lib/useController'
import { Glyph } from '../Glyphs'
import { CHAPTERS } from './chapters'
import { film } from './controller'
import './film.css'

const level = (edge: string, name: string, orientation: 'vertical' | 'horizontal', now: number) => (
  <div className={`edge ${edge}`} data-edge={edge} role="slider" tabIndex={0} aria-label={name} aria-orientation={orientation} aria-valuemin={0} aria-valuemax={16} aria-valuenow={now}>
    <i className="rail" />
  </div>
)

export function Film() {
  const root = useController(film)
  return (
    <section ref={root} className="section film" id="film" style={vars({ '--v': 0, '--b': 16, '--k': 0 })}>
      <div className="copy">
        <h2 className="big thickens" style={vars({ '--em': 4.45 })}>
          watch it.
        </h2>
        <p className="lead">
          <b>30 seconds, and you hold the remote.</b> Right edge for sound, left for brightness, top to seek.
        </p>
        <div className="pad" role="group" aria-label="The trailer’s trackpad">
          {level('right', 'Right edge: volume', 'vertical', 0)}
          {level('left', 'Left edge: brightness', 'vertical', 16)}
          {level('top', 'Top edge: seek', 'horizontal', 0)}
          <button type="button" className="corner top-right" data-corner="top-right" aria-label="Double-tap the top right corner: mute" />
          <button type="button" className="edge bottom" data-tap="">
            <span>tap to play</span>
          </button>
          <p className="caption">
            <b>slide the right edge up</b>
            <span>for sound</span>
          </p>
          <i className="finger" aria-hidden="true" />
        </div>
      </div>
      <div className="player-side">
        <div className="frame">
          <div className="inside">
            <video
              src={`${base}/trailer.mp4`}
              poster={`${base}/img/trailer.webp`}
              width={1280}
              height={720}
              muted
              loop
              playsInline
              preload="none"
              aria-label="The bezel trailer: each edge and corner of a MacBook trackpad doing its job"
            />
            <div className="hud" aria-hidden="true">
              <Glyph name="speaker" />
              <i />
            </div>
          </div>
        </div>
        <div className="chapters" role="group" aria-label="Parts of the trailer">
          {CHAPTERS.map(([name, at]) => (
            <button key={name} type="button" data-at={at} aria-current="false">
              {name}
            </button>
          ))}
        </div>
      </div>
    </section>
  )
}
