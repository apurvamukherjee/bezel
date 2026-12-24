'use client'

import { type Edge, vars } from '../../lib/dom'
import { useController } from '../../lib/useController'
import { Glyph } from '../Glyphs'
import { Dusk } from '../stage/Dusk'
import { display } from './controller'
import './display.css'

const EDGES: [edge: Edge, label: string, glyph: string][] = [
  ['right', 'Right edge: volume', 'speaker'],
  ['left', 'Left edge: brightness', 'sun'],
  ['top', 'Top edge: keyboard light', 'keys'],
  ['bottom', 'Bottom edge: track', 'next'],
]

/** The window you're reading this in, as the display: its own border swells to hold the level. */
export function Display() {
  const track = useController(display)
  return (
    <section ref={track} className="track" id="screen" style={vars({ '--length': 4.8 })}>
      <div className="display pin" data-style="edge">
        <Dusk fills />
        <i className="night" />
        <h2 className="big" style={vars({ '--em': 7.6 })}>
          your screen
          <br />
          has edges, too.
        </h2>
        <div className="tell">
          <p className="lead">
            <b>Levels can grow out of the display’s own border,</b> right beside your finger and four times as fine as the keys. Or macOS shows them, as it always has.
          </p>
          <fieldset className="either">
            <legend className="sr">Where levels appear</legend>
            <label>
              <input type="radio" name="levels" value="edge" defaultChecked />
              <span>edge of the screen</span>
            </label>
            <label>
              <input type="radio" name="levels" value="system" />
              <span>macOS</span>
            </label>
          </fieldset>
        </div>
        <div className="pad" role="group" aria-label="A trackpad for this window">
          {EDGES.map(([edge, label]) => (
            <div key={edge} className={`edge ${edge}`} data-edge={edge} role="slider" tabIndex={0} aria-label={label} aria-valuemin={0} aria-valuemax={100} aria-valuenow={0}>
              <i className="rail" />
            </div>
          ))}
          <p className="caption">
            <b>slide an edge</b>
            <span>and watch this window</span>
          </p>
          <i className="finger" aria-hidden="true" />
        </div>
        {EDGES.map(([edge, , glyph]) => (
          <div key={edge} className={`swell ${edge}`} aria-hidden="true">
            <Glyph name={glyph} />
            {edge === 'bottom' ? (
              <b>Next track</b>
            ) : (
              <>
                <i />
                <span>0 %</span>
              </>
            )}
          </div>
        ))}
        <div className="hud" aria-hidden="true">
          <Glyph name="speaker" />
          <i />
        </div>
      </div>
    </section>
  )
}
