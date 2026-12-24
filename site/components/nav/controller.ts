// The page has an edge of its own: sixteen segments that fill as you scroll.
import { $, $$, drawInto } from '../../lib/dom'
import { sound } from '../../lib/sound'

export function nav(root: HTMLElement, signal: AbortSignal) {
  const rail = $('.page-edge', root)
  const button = $('.sound', root)
  const links = $$<HTMLAnchorElement>('nav a[href^="#"]', root)
  const sections = links.map((link) => $(link.hash).closest('section') as HTMLElement)
  // The scenes that light the window's edges themselves.
  const scenes = [$('#top'), $('#screen')]
  let frame = 0
  let shown = -1

  const look = () => {
    frame = 0
    const { scrollHeight } = document.documentElement
    const at = Math.round((scrollY / (scrollHeight - innerHeight)) * 16)
    if (at !== shown) rail.style.setProperty('--at', String((shown = at)))
    const holds = (section: HTMLElement) => {
      const { top, bottom } = section.getBoundingClientRect()
      return top < innerHeight * 0.4 && bottom > innerHeight * 0.4
    }
    root.classList.toggle('away', !scenes.some(holds))
    const here = links.find((_, index) => holds(sections[index]))
    for (const link of links) link.toggleAttribute('data-here', link === here)
  }
  addEventListener('scroll', () => (frame ||= requestAnimationFrame(look)), { passive: true, signal })
  addEventListener('resize', () => (frame ||= requestAnimationFrame(look)), { signal })
  signal.addEventListener('abort', () => cancelAnimationFrame(frame))
  look()

  button.addEventListener(
    'click',
    () => {
      const on = sound.toggle()
      button.setAttribute('aria-pressed', String(on))
      drawInto($('svg', button), on ? 'speaker' : 'speaker-off')
    },
    { signal },
  )
}
