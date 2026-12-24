'use client'

import { repo } from '../base'
import { whenSeen } from '../lib/dom'
import { useController } from '../lib/useController'
import './ending.css'

const close = (root: HTMLElement, signal: AbortSignal) => {
  const mark = root.querySelector('.mark')
  if (mark) whenSeen(mark, signal, (seen) => mark.classList.toggle('closed', seen), { rootMargin: '0px 0px -18% 0px' })
}

/** The trackpad's four edges close into the b. */
export function Ending() {
  const root = useController(close)
  return (
    <footer ref={root} className="ending">
      <svg className="mark" viewBox="0 0 400 240" aria-hidden="true">
        <g>
          <path className="e r" d="M388 206V34" />
          <path className="e l" d="M12 206V34" />
          <path className="e t" d="M34 12H366" />
          <path className="e b" d="M34 228H366" />
        </g>
        <use className="full" href="#b" x="120" y="22" width="160" height="196" />
      </svg>
      <p className="name">bezel</p>
      <p className="by">by Apurva</p>
      <nav aria-label="Links">
        <a href={repo}>Source</a>
        <a href={`${repo}/releases`}>Releases</a>
        <a href={`${repo}/issues`}>Report a problem</a>
        <a href={`${repo}/blob/main/LICENSE`}>MIT license</a>
      </nav>
    </footer>
  )
}
