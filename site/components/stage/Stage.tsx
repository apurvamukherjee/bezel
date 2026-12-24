'use client'

import type { ReactNode } from 'react'
import { base } from '../../base'
import { vars } from '../../lib/dom'
import { useController } from '../../lib/useController'
import { Desktop } from '../Desktop'
import { Download } from '../Download'
import { Cover, Glyph, Mark } from '../Glyphs'
import { Steps } from '../Steps'
import { Dusk } from './Dusk'
import { type Scene, SCENES } from './scenes'
import './stage.css'
import { stage } from './controller'

// Seven rows of keys, every other one half a key to the left.
const KEYS = Array.from({ length: 7 }, (_, y) => Array.from({ length: 17 }, (_, x) => ({ x: y % 2 ? x - 0.5 : x, y }))).flat()

const lit = (word: string, from: number) => (
  <span className="w">
    {[...word].map((letter, i) => (
      <b key={i} style={vars({ '--i': from + i })}>
        {letter}
      </b>
    ))}
  </span>
)

const APPS = ['play', 'browser', 'b', 'search', 'code', 'grid']
const AppIcons = () =>
  APPS.map((name, i) => (
    <i key={name} className={`app-${name}`} style={vars({ '--i': i })}>
      {name === 'b' ? <Mark /> : <Glyph name={name} />}
    </i>
  ))

const Floods = () => (
  <div className="floods" aria-hidden="true">
    <div className="flood idle on" data-flood="idle">
      <div>
        <div className="art frames">
          <Steps count={6} />
        </div>
        <p className="word headline">
          <span>your trackpad</span>
          <span>has edges.</span>
        </p>
      </div>
    </div>
    <div className="flood volume" data-flood="volume">
      <div>
        <div className="art bars">
          <Steps count={16} />
        </div>
        <p className="word">volume.</p>
      </div>
    </div>
    <div className="flood brightness" data-flood="brightness">
      <div>
        <div className="art rings">
          <Steps count={16} />
        </div>
        <p className="word">brightness.</p>
        <div className="night" />
      </div>
    </div>
    <div className="flood keys" data-flood="keys">
      <div>
        <div className="art tiles">
          {KEYS.map(({ x, y }) => (
            <i key={`${x} ${y}`} style={vars({ '--x': x, '--y': y })} />
          ))}
        </div>
        <p className="word lit">
          {lit('keyboard', 0)} <br className="narrow" />
          {lit('light.', 8)}
        </p>
      </div>
    </div>
    <div className="flood tracks" data-flood="tracks">
      <div>
        <div className="art sleeves">
          <Cover className="here" />
          <Cover className="right" track={1} />
          <Cover className="left" track={2} />
        </div>
        <p className="word">
          next <br className="narrow" />
          track.
        </p>
        <p className="word back">
          last <br className="narrow" />
          track.
        </p>
      </div>
    </div>
    <div className="flood apps" data-flood="apps">
      <div>
        <div className="art icons">
          <AppIcons />
        </div>
        <p className="word">switch apps.</p>
      </div>
    </div>
    <div className="flood mission" data-flood="mission">
      <div>
        <div className="art panes">
          <Steps count={6} />
        </div>
        <p className="word">
          mission <br className="narrow" />
          control.
        </p>
      </div>
    </div>
    <div className="flood mute" data-flood="mute">
      <div>
        <div className="art bars">
          <Steps count={16} />
        </div>
        <p className="word">mute.</p>
      </div>
    </div>
  </div>
)

const Laptop = () => (
  <div className="laptop" aria-hidden="true">
    <picture>
      <source type="image/avif" srcSet={`${base}/img/laptop-900.avif 900w, ${base}/img/laptop.avif 1720w`} sizes="(min-width: 900px) 48vw, 80vw" />
      <img src={`${base}/img/laptop.webp`} width={1720} height={1600} alt="" fetchPriority="high" />
    </picture>
    <i className="tint" />
    <i className="glow" />
    <picture>
      <source type="image/avif" srcSet={`${base}/img/keylight.avif`} />
      <img className="keylight" src={`${base}/img/keylight.webp`} width={1720} height={1600} alt="" />
    </picture>
    <div className="space">
      <div className="screen">
        <div className="view desktop">
          <Desktop />
        </div>
        <div className="view player">
          <Cover className="cover" />
          <strong>Right Edge</strong>
          <small>bezel sessions</small>
          <div className="spectrum">
            <Steps count={26} />
          </div>
          <div className="progress">
            <i />
          </div>
          <div className="transport">
            <svg viewBox="0 0 90 20">
              <path d="M12 4v12L2 10zM22 4v12l-10-6zM40 3h4v14h-4zM48 3h4v14h-4zM68 4v12l10-6zM78 4v12l10-6z" fill="currentColor" />
            </svg>
          </div>
        </div>
        <div className="view photo">
          <Dusk />
          <i className="dim" />
        </div>
        <div className="view writer">
          <p>
            Lights off.
            <br />
            Keep typing.
            <i />
          </p>
        </div>
        <div className="menubar">
          <b>Finder</b>
          <span>File</span>
          <span>Edit</span>
          <span>View</span>
          <span>Window</span>
          <span>Help</span>
          <Mark />
          <time>9:41</time>
        </div>
        <i className="notch" />
        <div className="switcher">
          <AppIcons />
          <span>Music</span>
        </div>
        <div className="hud">
          <Glyph name="speaker" />
          <i />
        </div>
        <svg className="pointer" viewBox="0 0 16 22">
          <path d="M1 1v17l4.500-4 3 7 3-1.300-3-6.700H15z" fill="#111" stroke="#fff" strokeWidth="1.4" strokeLinejoin="round" />
        </svg>
      </div>
      <div className="deck">
        <i className="rail right" />
        <i className="rail left" />
        <i className="rail top" />
        <i className="rail bottom" />
        <i className="finger" />
      </div>
    </div>
  </div>
)

const Pad = () => (
  <div className="pad" id="pad" role="group" aria-label="A working drawing of the trackpad">
    <div className="edge right" data-edge="right" role="slider" tabIndex={0} aria-label="Right edge: volume" aria-orientation="vertical" aria-valuemin={0} aria-valuemax={16} aria-valuenow={9}>
      <i className="rail" />
    </div>
    <div className="edge left" data-edge="left" role="slider" tabIndex={0} aria-label="Left edge: brightness" aria-orientation="vertical" aria-valuemin={0} aria-valuemax={16} aria-valuenow={12}>
      <i className="rail" />
    </div>
    <div className="edge top" data-edge="top" role="slider" tabIndex={0} aria-label="Top edge: keyboard light" aria-orientation="horizontal" aria-valuemin={0} aria-valuemax={16} aria-valuenow={6}>
      <i className="rail" />
    </div>
    <div
      className="edge bottom"
      data-edge="bottom"
      role="slider"
      tabIndex={0}
      aria-label="Bottom edge: track"
      aria-orientation="horizontal"
      aria-valuemin={1}
      aria-valuemax={3}
      aria-valuenow={1}
      aria-valuetext="Right Edge"
    >
      <i className="rail" />
    </div>
    <button type="button" className="corner top-left" data-corner="top-left" aria-label="Double-tap the top left corner: Mission Control" />
    <button type="button" className="corner top-right" data-corner="top-right" aria-label="Double-tap the top right corner: mute" />
    <p className="caption">
      <b>slide along an edge</b>
      <span>or double-tap a top corner</span>
    </p>
    <i className="finger" aria-hidden="true" />
  </div>
)

const STORY: Partial<Record<Scene, ReactNode>> = {
  volume: (
    <>
      <b>Slide the right edge.</b> Up is louder, down is quieter, in the same 16 steps as the keys.
    </>
  ),
  brightness: (
    <>
      <b>Slide the left edge.</b> It sets the screen your pointer is on, external monitors included.
    </>
  ),
  keys: (
    <>
      <b>Slide the top edge.</b> Lights off, keep typing. In some apps this edge does the app’s own job.
    </>
  ),
  tracks: (
    <>
      <b>Swipe the bottom edge.</b> Swipe the other way for the last one.
    </>
  ),
  apps: (
    <>
      <b>Or let it switch apps.</b> Slide along the bottom to the one you want, then lift. Optional.
    </>
  ),
  mission: (
    <>
      <b>Double-tap the top left corner.</b> Every window at once. Again to go back.
    </>
  ),
  mute: (
    <>
      <b>Double-tap the top right corner.</b> Quiet. Again to bring the sound back.
    </>
  ),
}

export function Stage() {
  const track = useController(stage)
  return (
    <section ref={track} className="track" id="top" style={vars({ '--length': 1 + SCENES.reduce((sum, { length }) => sum + length, 0) })}>
      <i className="stop" id="edges" style={vars({ '--stop': SCENES[0].length + 0.35 })} />
      <div className="stage pin" data-scene="idle" style={vars({ '--v': 9, '--b': 12, '--k': 6, '--a': 0, '--at': 16 })}>
        <h1 className="sr">bezel: your trackpad has edges</h1>
        <Floods />
        <Laptop />
        <div className="control">
          <Pad />
          <div className="story">
            <div data-for="idle">
              <p>bezel turns the edges of your Mac’s trackpad into controls. It lives in the menu bar, and it’s free and open source.</p>
              <div className="offer">
                <Download />
              </div>
            </div>
            {SCENES.map(({ name }) => STORY[name] && <p key={name} data-for={name}>{STORY[name]}</p>)}
          </div>
        </div>
        <div className="window-edges" aria-hidden="true">
          <i className="rail right" />
          <i className="rail left" />
          <i className="rail top" />
          <i className="rail bottom" />
        </div>
      </div>
    </section>
  )
}
