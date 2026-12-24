'use client'

import { vars } from '../../lib/dom'
import { scrub } from '../../lib/progress'
import { useController } from '../../lib/useController'
import './statement.css'

const LINES: [text: string, em: number][] = [
  ['4 edges.', 4.35],
  ['you use 0.', 5.15],
  ['until now.', 4.9],
]

/** The trailer's opening line, lit by the scroll the way the keyboard light is. */
export function Statement() {
  const root = useController(scrub)
  return (
    <section ref={root} className="section statement">
      <h2 data-scrub="">
        <small>Your MacBook’s trackpad has</small>
        {LINES.map(([text, em], i) => (
          <span key={text} className="word" style={vars({ '--i': i, '--em': em })}>
            {text}
          </span>
        ))}
      </h2>
    </section>
  )
}
