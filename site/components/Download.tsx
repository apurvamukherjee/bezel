'use client'

import { repo } from '../base'
import { useRelease } from '../lib/release'

export function Download() {
  const release = useRelease()
  return (
    <>
      <a className="get" href={release?.url ?? `${repo}/releases/latest`}>
        Download for Mac
      </a>
      <small>
        <span>{release?.says ?? 'Latest release on GitHub'}</span>
        <br />
        macOS 14 or later, Apple silicon
      </small>
    </>
  )
}
