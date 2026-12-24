'use client'

import { vars } from '../../lib/dom'
import { useController } from '../../lib/useController'
import { Mark } from '../Glyphs'
import { Dusk } from '../stage/Dusk'
import { Steps } from '../Steps'
import './follow.css'
import { follow } from './controller'
import { FRONTS, JOBS } from './fronts'

const TABS = ['bezel', 'Releases', 'Recipes', 'Trains', 'Mail', 'Maps', 'Notes', 'Weather']
const KEY_ROWS = [13, 13, 12, 11, 8]

export function Follow() {
  const track = useController(follow)
  return (
    <section ref={track} className="track" id="apps" style={vars({ '--length': 4.2 })}>
      <div className="follow pin" data-front="tabs">
        <div className="copy">
          <h2 className="big" style={vars({ '--em': 4.75 })}>
            it follows
            <br />
            your app.
          </h2>
          <p className="lead">The top edge looks at the app in front. In most it’s the keyboard light. In a few it does that app’s own job, without being told.</p>
          <div className="fronts" role="group" aria-label="App in front">
            {JOBS.map((job) => (
              <button key={job} type="button" data-job={job} aria-pressed={job === 'tabs'}>
                {FRONTS[job].pick}
              </button>
            ))}
          </div>
        </div>
        <div className="front" data-front="tabs" aria-hidden="true">
          <header>
            <i />
            <i />
            <i />
            <span className="title">{FRONTS.tabs.title}</span>
          </header>
          <div className="job tabs">
            <ol>
              {TABS.map((tab, i) => (
                <li key={tab} className={i ? undefined : 'on'}>
                  {tab}
                </li>
              ))}
            </ol>
            <div className="sheet">
              <b>bezel</b>
              <i />
              <i />
              <i />
            </div>
          </div>
          <div className="job zoom">
            <div className="artboard">
              <Mark />
            </div>
            <output>100%</output>
          </div>
          <div className="job seek">
            <Dusk />
            <i className="nightfall" />
            <div className="scrub">
              <i />
            </div>
          </div>
          <div className="job backlight">
            {KEY_ROWS.map((count, row) => (
              <div key={row}>
                <Steps count={count} />
              </div>
            ))}
          </div>
        </div>
        <div className="longpad">
          <div className="edge top" data-edge="top" role="slider" tabIndex={0} aria-label="Top edge" aria-valuemin={0} aria-valuemax={7} aria-valuenow={0}>
            <i className="rail" />
          </div>
          <p>
            <b>slide the top edge</b>
            <span data-says="">{FRONTS.tabs.says}</span>
          </p>
          <i className="finger" aria-hidden="true" />
        </div>
      </div>
    </section>
  )
}
