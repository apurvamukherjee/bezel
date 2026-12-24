'use client'

import { type Edge, vars } from '../../lib/dom'
import { useController } from '../../lib/useController'
import { Glyph } from '../Glyphs'
import { jobs } from './controller'
import './jobs.css'
import { type Job, JOBS, PLACES } from './list'

const EDGES: Edge[] = ['right', 'left', 'top', 'bottom']
const START = PLACES.everywhere.jobs as Record<Edge, Job>

/** The app's settings window is a drawing of the trackpad, so here it's the trackpad on the page. */
export function Jobs() {
  const track = useController(jobs)
  return (
    <section ref={track} className="track jobs-track" id="settings" style={vars({ '--length': 4.4 })}>
      <div className="jobs pin">
        <div className="copy">
          <h2 className="big" style={vars({ '--em': 5.15 })}>
            any job.
            <br />
            any edge.
          </h2>
          <p className="lead">
            <b>Your trackpad is the settings window.</b> Click an edge, give it a job, slide it. Do it once for everywhere, or again for any one app.
          </p>
        </div>
        <fieldset className="either places">
          <legend className="sr">Where these jobs apply</legend>
          {Object.entries(PLACES).map(([place, { name }], i) => (
            <label key={place}>
              <input type="radio" name="place" value={place} defaultChecked={!i} />
              <span>{name}</span>
            </label>
          ))}
        </fieldset>
        <div className="pad" role="group" aria-label="The trackpad, as your settings">
          {EDGES.map((edge) => (
            <div key={edge} className={`edge ${edge}`} data-edge={edge} role="slider" tabIndex={0} aria-label={`${edge} edge: ${JOBS[START[edge]].name}`} aria-valuenow={0} style={vars({ '--lit': JOBS[START[edge]].colour, '--at': 8 })}>
              <i className="rail" />
            </div>
          ))}
          <p className="caption">
            <b>slide an edge</b>
            <span>or give it another job</span>
          </p>
          {EDGES.map((edge, i) => (
            <button key={edge} type="button" className={`tag ${edge} own`} data-pick={edge} aria-pressed={!i}>
              <Glyph name={JOBS[START[edge]].glyph} />
              <span>{JOBS[START[edge]].name}</span>
            </button>
          ))}
          <i className="finger" aria-hidden="true" />
        </div>
        <fieldset className="choices">
          <legend>
            what the <b>right edge</b> does
          </legend>
          <label className="only-in-app">
            <input type="radio" name="job" value="same" />
            <span>same as everywhere</span>
          </label>
          {Object.entries(JOBS).map(([job, { name, glyph, colour }]) => (
            <label key={job} style={vars({ '--colour': colour })}>
              <input type="radio" name="job" value={job} defaultChecked={job === START.right} />
              <span>
                <Glyph name={glyph} />
                {name}
              </span>
            </label>
          ))}
        </fieldset>
        <div className="more">
          <label className="reverse">
            <input type="checkbox" />
            the other way round
          </label>
          <label className="alone only-in-app">
            <input type="checkbox" />
            leave the trackpad alone here
          </label>
        </div>
      </div>
    </section>
  )
}
