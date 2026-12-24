'use client'

import { base } from '../../base'
import { vars } from '../../lib/dom'
import { scrub } from '../../lib/progress'
import { useController } from '../../lib/useController'
import './settings.css'

export function Settings() {
  const root = useController(scrub)
  return (
    <section ref={root} className="section settings">
      <div className="copy">
        <h2 className="big thickens" style={vars({ '--em': 3.2 })}>
          yours
          <br />
          to set.
        </h2>
        <p className="lead">
          <b>It lives under a small b in your menu bar.</b> The trackpad in its settings is live, so you can see what each edge and corner does as you touch it.
        </p>
      </div>
      <div className="tilt" data-scrub="">
        <img src={`${base}/img/settings.webp`} width={1560} height={1280} loading="lazy" alt="bezel’s settings: a live drawing of the trackpad with its four edges and four corners lit, labelled Keyboard light, Brightness, Volume and Tracks" />
      </div>
    </section>
  )
}
