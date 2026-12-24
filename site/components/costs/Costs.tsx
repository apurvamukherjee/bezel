'use client'

import { repo } from '../../base'
import { vars } from '../../lib/dom'
import { useController } from '../../lib/useController'
import { costs } from './controller'
import './costs.css'

export function Costs() {
  const root = useController(costs)
  return (
    <section ref={root} className="section costs" id="cost">
      <h2 className="big thickens" style={vars({ '--em': 7.35 })}>
        costs nothing.
      </h2>
      <div className="scope">
        <canvas aria-hidden="true" />
        <p data-quiet="">it moves while you do</p>
      </div>
      <p className="lead">
        <b>No finger, no work.</b> A trackpad only sends frames while something is touching it, so with your hands off it bezel has nothing to do. No timers, no polling.
      </p>
      <dl>
        <div className="rises">
          <dt>0.0 %</dt>
          <dd>CPU while idle</dd>
        </div>
        <div className="rises">
          <dt>11 MB</dt>
          <dd>of memory</dd>
        </div>
        <div className="rises">
          <dt>0 bytes</dt>
          <dd>sent anywhere. It has no network code, no analytics and no account.</dd>
        </div>
      </dl>
      <p className="fine">
        CPU and memory were measured over 60 idle seconds on an Apple silicon MacBook running macOS 26.7. The time each touch may take is held down by a{' '}
        <a href={`${repo}/blob/main/Tests/BezelCoreTests/BudgetTests.swift`}>benchmark</a> that runs on every push.
      </p>
    </section>
  )
}
