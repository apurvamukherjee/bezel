'use client'

import { repo } from '../../base'
import { useController } from '../../lib/useController'
import { useRelease } from '../../lib/release'
import { Glyph, Mark } from '../Glyphs'
import { nav } from './controller'
import './nav.css'

export function Nav() {
  const root = useController(nav)
  const release = useRelease()
  return (
    <header ref={root} className="bar">
      <div className="pill">
        <a className="brand" href="#top" aria-label="bezel, back to the top">
          <Mark />
          bezel
        </a>
        <nav aria-label="On this page">
          <a href="#edges">edges</a>
          <a href="#screen">screen</a>
          <a href="#apps">apps</a>
          <a href="#settings">settings</a>
          <a href="#corners">corners</a>
          <a href="#snap">windows</a>
          <a href="#film">film</a>
          <a href="#install">install</a>
        </nav>
        <button type="button" className="sound" aria-label="Sound" aria-pressed="false">
          <Glyph name="speaker-off" />
        </button>
        <a className="code-link" href={repo}>
          GitHub
        </a>
        <a className="download" href={release?.url ?? `${repo}/releases/latest`}>
          Download
        </a>
      </div>
      <i className="rail page-edge" aria-hidden="true" />
    </header>
  )
}
