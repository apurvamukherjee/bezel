'use client'

import type { Corner } from '../../lib/dom'
import { vars } from '../../lib/dom'
import { useController } from '../../lib/useController'
import { Desktop } from '../Desktop'
import { Glyph, Mark } from '../Glyphs'
import { Steps } from '../Steps'
import { ACTIONS } from './actions'
import './corners.css'
import { corners } from './controller'

const PAD: [corner: Corner, does: string][] = [
  ['top-left', 'Mission Control'],
  ['top-right', 'Mute'],
  ['bottom-left', 'Nothing'],
  ['bottom-right', 'Nothing'],
]

export function Corners() {
  const root = useController(corners)
  return (
    <section ref={root} className="section corners" id="corners">
      <div className="rig">
        <div className="mini" aria-hidden="true">
          <Desktop />
          <div className="menubar">
            <b>Finder</b>
            <span>File</span>
            <span>Edit</span>
            <span>View</span>
            <Mark />
            <time>9:41</time>
          </div>
          <div className="dock">
            <Steps count={6} />
          </div>
          <div className="hud">
            <Glyph name="speaker" />
            <i />
            <span />
          </div>
          <div className="spot">
            Spotlight
            <i />
          </div>
          <div className="shot" />
          <div className="lock">
            <b>9:41</b>
            <span>Locked</span>
          </div>
          <div className="asleep" />
        </div>
        <div className="pad small" role="group" aria-label="Corners">
          {PAD.map(([corner, does], i) => (
            <button key={corner} type="button" className={`corner ${corner}`} data-corner={corner} aria-pressed={i === 0}>
              <span>{does}</span>
            </button>
          ))}
          <p className="caption">
            <b>double-tap</b>
          </p>
          <i className="finger" aria-hidden="true" />
        </div>
      </div>
      <div className="copy">
        <h2 className="big thickens" style={vars({ '--em': 5.75 })}>
          double-tap
          <br />a corner.
        </h2>
        <p className="lead">
          <b>4 corners, 15 things they can do.</b> Pick a corner on the trackpad, then what it does. A tap that lands on a corner never clicks what’s under the pointer.
        </p>
        <fieldset className="actions">
          <legend className="sr">What the chosen corner does</legend>
          {ACTIONS.map(({ id, name, glyph, colour }) => (
            <label key={id} className="rises" style={vars({ '--colour': colour })}>
              <input type="radio" name="action" value={id} defaultChecked={id === 'missionControl'} />
              <span>
                <Glyph name={glyph} />
                {name}
              </span>
            </label>
          ))}
        </fieldset>
      </div>
    </section>
  )
}
