// The top edge, long enough to use a whole arm on, and the app in front of it. Scrolling
// walks through the apps; a finger on the strip takes over in whichever one is showing.
import { $, $$, clamp, moveFinger, ring } from '../../lib/dom'
import { wirePad } from '../../lib/pad'
import { between, ease, whenScrolled } from '../../lib/scroll'
import { FRONTS, type Job, JOBS } from './fronts'

export function follow(track: HTMLElement, signal: AbortSignal) {
  const section = $('.pin', track)
  const front = $('.front', section)
  const pad = $('.longpad', section)
  const slider = $('[role=slider]', pad)
  const finger = $('.finger', pad)
  const tabs = $$('.job.tabs li', front)
  const picks = $$('.fronts button', section)
  const at = { tabs: 0, zoom: 4, seek: 0, backlight: 0 }
  let job: Job | null = null
  const most = (of: Job) => FRONTS[of].steps

  function draw(next: Job) {
    const level = at[next]
    const { says, title } = FRONTS[next]
    let value = `${level} of ${most(next)}`
    if (next !== job) {
      job = next
      section.dataset.front = front.dataset.front = next
      $('[data-says]', pad).textContent = says
      $('.title', front).textContent = title
      for (const pick of picks) pick.setAttribute('aria-pressed', String(pick.dataset.job === next))
      slider.setAttribute('aria-label', `Top edge: ${says}`)
      slider.setAttribute('aria-valuemax', String(most(next)))
    }
    section.style.setProperty('--k', String((level / most(next)) * 16))
    if (next === 'tabs') {
      tabs.forEach((tab, index) => tab.classList.toggle('on', index === level))
      value = tabs[level].textContent ?? ''
      $('.sheet b', front).textContent = value
    } else if (next === 'zoom') {
      const zoom = 2 ** ((level - 4) / 3)
      value = `${Math.round(zoom * 100)}%`
      $('.artboard', front).style.transform = `scale(${zoom})`
      $('.zoom output', front).textContent = value
    }
    slider.setAttribute('aria-valuenow', String(level))
    slider.setAttribute('aria-valuetext', value)
  }
  function set(of: Job, level: number) {
    if (of === job && level === at[of]) return
    at[of] = level
    ring(finger)
    draw(of)
  }

  wirePad(pad, signal, {
    edges: ['top'],
    count: () => (job ? most(job) : 16),
    // The strip stands for the top edge alone, so all of it counts as edge.
    band: 200,
    on: {
      step: (_edge, steps, fine) => job && set(job, clamp(at[job] + (fine ? Math.trunc(steps / 4) : steps), 0, most(job))),
      point: (u, v, down) => moveFinger(finger, u, v, down),
      leave: () => finger.classList.remove('on'),
    },
  })

  whenScrolled(
    track,
    signal,
    (progress) => {
      const beat = Math.min(Math.floor(progress * JOBS.length), JOBS.length - 1)
      const along = ease(between(progress * JOBS.length - beat, 0.08, 0.86))
      set(JOBS[beat], Math.round(along * most(JOBS[beat])))
      moveFinger(finger, 0.045 + 0.91 * along, 0.24, along > 0 && along < 1)
    },
    { pinned: true },
  )
  for (const [index, pick] of picks.entries()) {
    pick.addEventListener(
      'click',
      () => {
        const { top, height } = track.getBoundingClientRect()
        scrollTo({ top: scrollY + top + ((index + 0.5) / JOBS.length) * (height - innerHeight) })
      },
      { signal },
    )
  }
}
