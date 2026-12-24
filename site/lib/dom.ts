import type { CSSProperties } from 'react'

/** The one element that matches. The page is written by hand, so a miss is a mistake in it. */
export function $<T extends Element = HTMLElement>(selector: string, root: ParentNode = document): T {
  const found = root.querySelector<T>(selector)
  if (!found) throw new Error(`Nothing on the page matches ${selector}`)
  return found
}
export const $$ = <T extends Element = HTMLElement>(selector: string, root: ParentNode = document) => [...root.querySelectorAll<T>(selector)]

export const clamp = (value: number, low: number, high: number) => Math.min(Math.max(value, low), high)

export const reduced = () => matchMedia('(prefers-reduced-motion: reduce)').matches

/** Custom properties, typed as a style. */
export const vars = (properties: Record<`--${string}`, string | number>) => properties as CSSProperties

export const use = (svg: ParentNode, symbol: string) => $('use', svg).setAttribute('href', `#${symbol}`)

/** Calls back when `el` enters or leaves the window, until `signal` aborts. */
export function whenSeen(el: Element, signal: AbortSignal, callback: (seen: boolean) => void, options?: IntersectionObserverInit) {
  const observer = new IntersectionObserver((entries) => callback(entries[entries.length - 1].isIntersecting), options)
  observer.observe(el)
  signal.addEventListener('abort', () => observer.disconnect())
}

export function whenResized(el: Element, signal: AbortSignal, callback: () => void) {
  const observer = new ResizeObserver(callback)
  observer.observe(el)
  signal.addEventListener('abort', () => observer.disconnect())
}

/** Moves a drawn finger inside a pad; `u`, `v` run 0..1 from the top left. */
export function moveFinger(finger: HTMLElement, u: number, v: number, down = false) {
  const { clientWidth, clientHeight } = finger.parentElement!
  finger.style.transform = `translate(${u * clientWidth}px, ${v * clientHeight}px)`
  finger.classList.add('on')
  finger.classList.toggle('down', down)
}

/** A ring leaves the finger on each step, as it does in the film. */
export function ring(finger: HTMLElement) {
  if (reduced()) return
  const circle = document.createElement('i')
  circle.className = 'ring'
  finger.append(circle)
  circle.animate([{ transform: 'scale(1)', opacity: 0.8 }, { transform: 'scale(3.2)', opacity: 0 }], { duration: 600, easing: 'ease-out' }).onfinish = () => circle.remove()
}

export function ripple(pad: HTMLElement, corner: Corner) {
  const circle = document.createElement('i')
  circle.className = 'ripple'
  const spot = $(`[data-corner=${corner}]`, pad)
  const [end, side] = corner.split('-')
  circle.style.left = `${side === 'left' ? spot.offsetWidth * 0.3 : pad.clientWidth - spot.offsetWidth * 0.3}px`
  circle.style.top = `${end === 'top' ? spot.offsetHeight * 0.3 : pad.clientHeight - spot.offsetHeight * 0.3}px`
  setTimeout(() => circle.remove(), 900)
  pad.append(circle)
}

export type Edge = 'left' | 'right' | 'top' | 'bottom'
export type Corner = 'top-left' | 'top-right' | 'bottom-left' | 'bottom-right'
