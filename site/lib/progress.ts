import { $$, clamp } from './dom'
import { whenScrolled } from './scroll'

/** Gives every `[data-scrub]` inside `root` its own way through the window as `--p`, 0 to 1. */
export function scrub(root: HTMLElement, signal: AbortSignal) {
  for (const el of $$('[data-scrub]', root)) {
    // The first and last stretch are spent at the window's edge, where nobody is looking.
    whenScrolled(el, signal, (progress) => el.style.setProperty('--p', clamp((progress - 0.22) / 0.46, 0, 1).toFixed(3)))
  }
}
