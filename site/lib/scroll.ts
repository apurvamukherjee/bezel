import { clamp, reduced } from './dom'

/**
 * Calls back with how far the page has scrolled through `track`, 0 to 1. A pinned track runs
 * while its picture stands still; any other runs from entering the window to leaving it. The
 * number eases after the page, so the notches of a wheel don't show. Scrolling itself is untouched.
 */
export function whenScrolled(track: HTMLElement, signal: AbortSignal, callback: (progress: number) => void, { pinned = false } = {}) {
  let target = 0
  let shown = -1
  let frame = 0
  let last = 0

  const measure = () => {
    const { top, height } = track.getBoundingClientRect()
    return clamp(pinned ? -top / (height - innerHeight) : (innerHeight - top) / (innerHeight + height), 0, 1)
  }
  const step = (now: number) => {
    const passed = Math.min(now - last, 60)
    last = now
    const gap = target - shown
    shown = shown < 0 || reduced() || Math.abs(gap) < 0.0003 ? target : shown + gap * (1 - Math.exp(-passed / 90))
    callback(shown)
    frame = shown === target ? 0 : requestAnimationFrame(step)
  }
  const look = () => {
    target = measure()
    if (target === shown || frame) return
    last = performance.now() - 16
    frame = requestAnimationFrame(step)
  }
  addEventListener('scroll', look, { passive: true, signal })
  addEventListener('resize', look, { signal })
  signal.addEventListener('abort', () => cancelAnimationFrame(frame))
  look()
}

/** Where `x` stands between `from` and `to`, 0 to 1. */
export const between = (x: number, from: number, to: number) => clamp((x - from) / (to - from), 0, 1)

/** Slow at both ends. */
export const ease = (x: number) => 0.5 - 0.5 * Math.cos(Math.PI * clamp(x, 0, 1))
