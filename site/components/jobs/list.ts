// What a slide can do, as in Sources/BezelCore/Settings/EdgeJob.swift: `steps` is how many
// of them a full slide covers.
import type { Edge } from '../../lib/dom'

const PLAIN = 'var(--paper)'
export const JOBS = {
  volume: { name: 'volume', glyph: 'speaker', steps: 16, colour: 'var(--volume)' },
  brightness: { name: 'brightness', glyph: 'sun', steps: 16, colour: 'var(--brightness)' },
  keyboardLight: { name: 'keyboard light', glyph: 'keys', steps: 16, colour: 'var(--keys)' },
  microphone: { name: 'microphone level', glyph: 'mic', steps: 16, colour: PLAIN },
  tracks: { name: 'change track', glyph: 'next', steps: 1, colour: 'var(--tracks)' },
  arrows: { name: 'arrow keys', glyph: 'arrows', steps: 16, colour: PLAIN },
  apps: { name: 'switch apps', glyph: 'grid', steps: 9, colour: 'var(--apps)' },
  desktops: { name: 'switch desktops', glyph: 'desktop', steps: 4, colour: PLAIN },
  tabs: { name: 'switch tabs', glyph: 'windows', steps: 8, colour: PLAIN },
  zoom: { name: 'zoom', glyph: 'zoom', steps: 8, colour: PLAIN },
  undo: { name: 'undo and redo', glyph: 'undo', steps: 12, colour: PLAIN },
  keys: { name: 'your own keys', glyph: 'command', steps: 8, colour: PLAIN },
  nothing: { name: 'nothing', glyph: 'off', steps: 1, colour: PLAIN },
} as const
export type Job = keyof typeof JOBS

export type Place = 'everywhere' | 'safari' | 'preview' | 'terminal'
export interface Rule {
  name: string
  jobs: Partial<Record<Edge, Job>>
  /** What bezel does with the top edge there without being told. */
  builtIn?: Job
  /** The trackpad is left alone. */
  rests?: boolean
}
/** Everywhere, and three apps with rules of their own. */
export const PLACES: Record<Place, Rule> = {
  everywhere: { name: 'everywhere', jobs: { right: 'volume', left: 'brightness', top: 'keyboardLight', bottom: 'tracks' } },
  safari: { name: 'in Safari', jobs: { left: 'undo', bottom: 'apps' }, builtIn: 'tabs' },
  preview: { name: 'in Preview', jobs: { right: 'zoom', bottom: 'keys' }, builtIn: 'zoom' },
  terminal: { name: 'in Terminal', jobs: {}, rests: true },
}
