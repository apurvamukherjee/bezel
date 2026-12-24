'use client'

import { vars } from '../../lib/dom'
import { useController } from '../../lib/useController'
import { Glyph, Mark } from '../Glyphs'
import { BEATS } from './beats'
import './snap.css'
import { snap, type Target } from './controller'

const COMPASS: ([target: Target, label: string, turn: number] | null)[] = [
  ['topLeft', 'Top left quarter', -45],
  ['fill', 'Fill the screen', 0],
  ['topRight', 'Top right quarter', 45],
  ['left', 'Left half', -90],
  null,
  ['right', 'Right half', 90],
  ['bottomLeft', 'Bottom left quarter', -135],
  ['restore', 'Put it back', 180],
  ['bottomRight', 'Bottom right quarter', 135],
]

export function Snap() {
  const track = useController(snap)
  return (
    <section ref={track} className="track" id="windows" style={vars({ '--length': 1 + BEATS.length * 0.5 })}>
      <div className="snap pin">
        <h2 className="sr">Snap windows</h2>
        <div className="copy">
          <p className="lead">
            <b>Swipe two fingers on any title bar.</b> The same swipe again steps from a half to two thirds to a third, and a long sideways one throws the window to the next display. It’s off until you turn it on.
          </p>
          <div className="compass" role="group" aria-label="Swipe directions">
            {COMPASS.map((way, i) =>
              way ? (
                <button key={way[0]} type="button" data-snap={way[0]} aria-label={way[1]}>
                  <span style={{ rotate: `${way[2]}deg` }}>
                    <Glyph name="arrow" />
                  </span>
                </button>
              ) : (
                <i key={i} />
              ),
            )}
          </div>
          <p className="sr" role="status" />
        </div>
        <div className="displays">
          <div className="display one" />
          <div className="display two" />
          <div className="ghost" />
          <div className="snapwin">
            <header>
              <i />
              <i />
              <i />
              <span>drag this title bar</span>
            </header>
            <Mark />
            <i className="two" aria-hidden="true" />
          </div>
        </div>
        <p className="word says" aria-hidden="true" style={vars({ '--em': 7.6 })}>
          snap windows.
        </p>
      </div>
    </section>
  )
}
