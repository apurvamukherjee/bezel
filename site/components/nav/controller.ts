// The page has an edge of its own: sixteen segments that fill as you scroll.
import { $, $$, drawInto } from '../../lib/dom'
import { sound } from '../../lib/sound'

export function nav(root: HTMLElement, signal: AbortSignal) {
  const rail = $('.page-edge', root)
  const button = $('.sound', root)
  const links = $$<HTMLAnchorElement>('nav a[href^="#"]', root)
  const sections = links.map((link) => $(link.hash).closest('section') as HTMLElement)
  const stage = $('#top')
  let frame = 0
  let shown = -1

  const look = () => {
    frame = 0
    const { scrollHeight } = document.documentElement
    const at = Math.round((scrollY / (scrollHeight - innerHeight)) * 16)
    if (at !== shown) rail.style.setProperty('--at', String((shown = at)))
    // The stage lights the window's edges itself.
    root.classList.toggle('away', stage.getBoundingClientRect().bottom < innerHeight * 0.4)
    const here = links.find((_, index) => {
      const { top, bottom } = sections[index].getBoundingClientRect()
      return top < innerHeight * 0.4 && bottom > innerHeight * 0.4
    })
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
