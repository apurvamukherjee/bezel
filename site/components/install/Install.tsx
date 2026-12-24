'use client'

import { vars } from '../../lib/dom'
import { scrub } from '../../lib/progress'
import { useController } from '../../lib/useController'
import { Download } from '../Download'
import { Mark } from '../Glyphs'
import './install.css'

export function Install() {
  const root = useController(scrub)
  return (
    <section ref={root} className="section install" id="install">
      <div className="ask">
        <h2 className="big thickens" style={vars({ '--em': 5.05 })}>
          put it on
          <br />
          your Mac.
        </h2>
        <div className="offer">
          <Download />
        </div>
      </div>
      <div className="dmg" data-scrub="" aria-hidden="true">
        <header>
          <i />
          <i />
          <i />
          <span>bezel</span>
        </header>
        <div className="drop">
          <i className="slot" />
          <svg className="way" viewBox="0 0 200 40">
            <path d="M4 20h180M168 6l18 14-18 14" />
          </svg>
          <span className="folder">
            <i />
            Applications
          </span>
          <span className="app">
            <i>
              <Mark />
            </i>
            bezel
          </span>
        </div>
      </div>
      <ol>
        <li>
          <b>Drag it in.</b> Download the DMG, open it and drag bezel to Applications.
        </li>
        <li>
          <b>Let it open.</b> This early build isn’t notarized yet, so macOS blocks it the first time. Open it, then go to System Settings, Privacy &amp; Security, and click Open Anyway.
        </li>
        <li>
          <b>Slide the right edge.</b> Volume, brightness and the keyboard light work straight away. The rest needs Accessibility, because macOS asks for it before an app can press keys for you or hold the pointer still. From macOS 27.3 it’s under Privacy &amp; Security, System &amp; App Protection Override.
        </li>
      </ol>
      <p className="note">Levels on the edge of the screen, held corners, bottom-edge taps, window swipes and Magic Mouse are optional. Turn them on in Settings, under the small b in your menu bar.</p>
    </section>
  )
}
