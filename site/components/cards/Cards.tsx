'use client'

import type { ReactNode } from 'react'
import { vars } from '../../lib/dom'
import { scrub } from '../../lib/progress'
import { useController } from '../../lib/useController'
import { Glyph, Mark } from '../Glyphs'
import { Steps } from '../Steps'
import './cards.css'

const Card = ({ name, title, children, picture }: { name: string; title: string; children: ReactNode; picture: ReactNode }) => (
  <article className={`card ${name}`} data-scrub="">
    <div className="picture">{picture}</div>
    <h3>{title}</h3>
    <p>{children}</p>
  </article>
)

const Ruler = ({ label }: { label: ReactNode }) => (
  <div className="ruler">
    <span>{label}</span>
    <div>
      <i className="fill" />
      <i className="dot" />
    </div>
  </div>
)

const REST = [
  ['Games', 'play', true],
  ['Design', 'code', true],
  ['Music', 'next', false],
] as const
const ZONES = [
  ['last track', 'next', 'flip'],
  ['play or pause', 'play', ''],
  ['next track', 'next', ''],
] as const

const PAUSES = ['on', 'for 15 minutes', 'for an hour', 'until tomorrow morning']

/** The smaller things, each a drawing whose finger moves as you scroll past it. */
export function Cards() {
  const root = useController(scrub)
  return (
    <section ref={root} className="section cards" id="more">
      <h2 className="big thickens" style={vars({ '--em': 5.6 })}>
        the details.
      </h2>
      <div className="grid">
        <Card
          name="ticks"
          title="Every step ticks"
          picture={
            <>
              <Ruler label="a slide" />
              <div className="fine-one">
                <Ruler
                  label={
                    <>
                      the same slide with <kbd>⇧</kbd> <kbd>⌥</kbd>
                    </>
                  }
                />
              </div>
            </>
          }
        >
          You feel all 16 in the trackpad, light, medium, strong or off, with a firmer bump at the ends. Hold <kbd>⇧</kbd> <kbd>⌥</kbd> for quarter steps.
        </Card>
        <Card
          name="still"
          title="The pointer stays put"
          picture={
            <>
              <div className="glass">
                <svg viewBox="0 0 16 22" aria-hidden="true">
                  <path d="M1 1v17l4.500-4 3 7 3-1.300-3-6.700H15z" fill="#0a0a0b" stroke="#fff" strokeWidth="1.4" strokeLinejoin="round" />
                </svg>
              </div>
              <div className="touch">
                <i className="dot" />
              </div>
            </>
          }
        >
          It waits where you left it while your finger is on an edge.
        </Card>
        <Card
          name="rest"
          title="Off where you say"
          picture={REST.map(([name, glyph, off]) => (
            <label key={name}>
              <Glyph name={glyph} />
              {name}
              <input type="checkbox" defaultChecked={!off} aria-label={`Edges on in ${name}`} />
            </label>
          ))}
        >
          Edges rest while a game is in front, and in any app you turn them off in, from Settings or straight from the menu.
        </Card>
        <Card
          name="screens"
          title="Whichever screen you point at"
          picture={
            <>
              <div className="near">
                <Glyph name="sun" />
              </div>
              <div className="far">
                <Glyph name="sun" />
              </div>
              <svg className="arrow" viewBox="0 0 16 22" aria-hidden="true">
                <path d="M1 1v17l4.500-4 3 7 3-1.300-3-6.700H15z" fill="#0a0a0b" stroke="#fff" strokeWidth="1.4" strokeLinejoin="round" />
              </svg>
            </>
          }
        >
          Brightness follows the pointer to your external monitors. Ones that don’t take commands are dimmed in software instead.
        </Card>
        <Card
          name="taps"
          title="Tap the bottom edge"
          picture={
            <fieldset>
              <legend className="sr">Try a third of the edge</legend>
              {ZONES.map(([does, glyph, flip], i) => (
                <label key={does}>
                  <input type="radio" name="zone" defaultChecked={i === 1} />
                  <span>
                    <Glyph name={glyph} className={flip || undefined} />
                    {does}
                  </span>
                </label>
              ))}
            </fieldset>
          }
        >
          Left third, middle, right third. Optional, and off until you turn it on.
        </Card>
        <Card
          name="mouse"
          title="Magic Mouse, too"
          picture={
            <div className="body">
              <i className="rail left" />
              <i className="rail right" />
              <i className="dot" />
              <i className="dot other" />
            </div>
          }
        >
          Slide a side for the same job as that edge. Also optional.
        </Card>
        <Card
          name="mean"
          title="Only when you mean it"
          picture={
            <svg viewBox="0 0 640 300" aria-hidden="true">
              <rect x="4" y="4" width="632" height="292" rx="34" className="plate" />
              <rect x="570" y="40" width="46" height="220" rx="16" className="band" />
              <path className="yes" pathLength="1" d="M593 240V66" />
              <path className="no" pathLength="1" d="M612 92H452" />
              <path className="no" pathLength="1" d="M330 226C420 236 500 226 590 170" />
              <path className="no" pathLength="1" d="M210 230V90M250 230V90" />
              <g className="crosses">
                <path d="m440 80 24 24m0-24-24 24M578 158l24 24m0-24-24 24M218 58l24 24m0-24-24 24" />
              </g>
            </svg>
          }
        >
          A slide has to start on the edge and run along it. Swipes inward, fingers dragged onto the edge, two fingers at once and touches right after typing are left alone.
        </Card>
        <Card
          name="pause"
          title="See it, pause it"
          picture={
            <fieldset>
              <legend className="sr">Pause bezel</legend>
              <div className="map" aria-hidden="true">
                <span>
                  <Glyph name="keys" />
                  Keyboard light
                </span>
                <span>
                  <Glyph name="sun" />
                  Brightness
                </span>
                <span>
                  <Glyph name="speaker" />
                  Volume
                </span>
                <span>
                  <Glyph name="next" />
                  Tracks
                </span>
              </div>
              {PAUSES.map((name, i) => (
                <label key={name}>
                  <input type="radio" name="pause" defaultChecked={!i} />
                  <span>{name}</span>
                </label>
              ))}
            </fieldset>
          }
        >
          The small b in your menu bar shows what every edge does in the app in front. Need them out of the way? Pause them there for 15 minutes, an hour or until tomorrow morning.
        </Card>
        <Card
          name="carry"
          title="Take it to your next Mac"
          picture={
            <>
              <i className="mac" />
              <i className="mac" />
              <div className="file">
                <Mark />
                <b>bezel settings</b>
              </div>
            </>
          }
        >
          Every edge, corner and app rule goes into one file. Export it, import it on another Mac, or start over.
        </Card>
        <Card
          name="yours"
          title="As wide as you like"
          picture={
            <div className="touch">
              <Steps count={1} />
            </div>
          }
        >
          Edge width from 3 to 12 mm, sensitivity, how much of a side counts, a key to hold. Any edge can run the other way, or be off.
        </Card>
      </div>
    </section>
  )
}
