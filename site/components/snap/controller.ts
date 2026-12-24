// Title-bar swipes. The directions, distances and sizes are the app's own:
// SwipeRecognizer.swift and SnapLayout.swift. Scrolling plays them in turn; dragging the
// title bar or pressing an arrow does them by hand.
import { $, $$, clamp, reduced } from '../../lib/dom'
import { between, ease, whenScrolled } from '../../lib/scroll'
import { BEATS } from './beats'

const SECTORS = ['right', 'topRight', 'fill', 'topLeft', 'left', 'bottomLeft', 'restore', 'bottomRight'] as const
export type Target = (typeof SECTORS)[number] | 'throw'
interface Frame {
  left: number
  top: number
  width: number
  height: number
}
const START = 10 // mm before a swipe points anywhere
const THROW = 28 // mm sideways that sends the window to the next display
const PX_PER_MM = 4.2
// In percent of the space both displays stand in.
const HOME: Frame = { left: 15, top: 19, width: 40, height: 56 }
const ONE: Frame = { left: 1.2, top: 2.8, width: 71.6, height: 94.4 }
const TWO: Frame = { left: 78.2, top: 27.8, width: 20.6, height: 69.4 }
const WORDS: Record<Target, [word: string, em: number][]> = {
  fill: [['fill.', 1.95], ['a column.', 5]],
  left: [['half.', 2.4], ['two thirds.', 5.4], ['a third.', 3.7]],
  right: [['half.', 2.4], ['two thirds.', 5.4], ['a third.', 3.7]],
  topLeft: [['a quarter.', 4.9]], topRight: [['a quarter.', 4.9]], bottomLeft: [['a quarter.', 4.9]], bottomRight: [['a quarter.', 4.9]],
  restore: [['and back.', 4.9]],
  throw: [['next display.', 6.5]],
}

export function snap(track: HTMLElement, signal: AbortSignal) {
  const root = $('.pin', track)
  const win = $('.snapwin', root)
  const shadow = $('.ghost', root)
  const word = $('.says', root)
  const status = $('[role=status]', root)
  const fingers = $('.swipe', win)
  const bar = $('header', win)
  let last: Target | null = null
  let step = 0
  let away = false

  const place = (el: HTMLElement, { left, top, width, height }: Frame) =>
    Object.assign(el.style, { left: `${left}%`, top: `${top}%`, width: `${width}%`, height: `${height}%` })
  function say([text, em]: [string, number]) {
    if (word.textContent === text) return
    word.textContent = text
    word.style.setProperty('--em', String(em))
    if (!reduced()) word.animate([{ fontWeight: 200, transform: 'translateY(.12em)' }, { fontWeight: 900, transform: 'none' }], { duration: 420, easing: 'cubic-bezier(.16, 1, .3, 1)' })
  }

  function frameFor(target: Target, times: number): Frame {
    const screen = away ? TWO : ONE
    const { left, top, width: w, height: h } = screen
    if (target === 'restore') return HOME
    if (target === 'throw') return away ? ONE : TWO
    if (target === 'fill') return times % 2 ? { left: left + w / 6, top, width: (w * 2) / 3, height: h } : screen
    if (target === 'left' || target === 'right') {
      const width = w * [1 / 2, 2 / 3, 1 / 3][times % 3]
      return { left: target === 'left' ? left : left + w - width, top, width, height: h }
    }
    return {
      left: target.endsWith('Left') ? left : left + w / 2,
      top: target.startsWith('top') ? top : top + h / 2,
      width: w / 2,
      height: h / 2,
    }
  }
  const nextStep = (target: Target) => (target === last ? step + 1 : 0)

  function go(target: Target, times = nextStep(target)) {
    place(win, frameFor(target, times))
    if (target === 'throw') away = !away
    if (target === 'restore') away = false
    last = target
    step = times
    say(WORDS[target][times % WORDS[target].length])
  }

  // ---------------------------------------------------------------- by hand
  function targetFor(dx: number, dy: number): Target | null {
    const distance = Math.hypot(dx, dy) / PX_PER_MM
    if (distance < START) return null
    const degrees = (Math.atan2(-dy, dx) * 180) / Math.PI
    const target = SECTORS[Math.floor(((degrees + 360 + 22.5) % 360) / 45)]
    return distance >= THROW && target === (away ? 'left' : 'right') ? 'throw' : target
  }
  let from: { x: number; y: number } | null = null
  let target: Target | null = null
  bar.addEventListener(
    'pointerdown',
    (event) => {
      if (event.button > 0) return
      bar.setPointerCapture(event.pointerId)
      from = { x: event.clientX, y: event.clientY }
      target = null
      fingers.style.opacity = '0'
    },
    { signal },
  )
  bar.addEventListener(
    'pointermove',
    (event) => {
      if (!from) return
      target = targetFor(event.clientX - from.x, event.clientY - from.y)
      shadow.style.opacity = target ? '1' : '0'
      if (target) place(shadow, frameFor(target, nextStep(target)))
    },
    { signal },
  )
  const done = (commit: boolean) => () => {
    if (from && target && commit) go(target)
    from = target = null
    shadow.style.opacity = '0'
  }
  bar.addEventListener('pointerup', done(true), { signal })
  bar.addEventListener('pointercancel', done(false), { signal })
  for (const button of $$('[data-snap]', root)) {
    button.addEventListener(
      'click',
      () => {
        go(button.dataset.snap as Target)
        status.textContent = word.textContent
      },
      { signal },
    )
  }

  // ---------------------------------------------------------------- by scrolling
  let shown = -1
  function rest(beat: number) {
    if (beat === shown) return
    shown = beat
    away = false
    if (beat > 0) return go(BEATS[beat - 1].target, BEATS[beat - 1].times)
    place(win, HOME)
    last = null
    say(['snap windows.', 7.6])
  }
  place(shadow, HOME)
  whenScrolled(
    track,
    signal,
    (progress) => {
      const at = clamp(progress * (BEATS.length + 0.55) - 0.25, 0, BEATS.length - 0.001)
      const beat = Math.floor(at)
      const t = at - beat
      const { towards: [x, y], far = 46 } = BEATS[beat]
      const swiped = ease(between(t, 0.05, 0.42)) * far
      fingers.style.opacity = t > 0.02 && t < 0.42 && progress > 0 ? '1' : '0'
      fingers.style.transform = `translate(${x * swiped}px, ${y * swiped}px)`
      rest(t < 0.42 ? beat : beat + 1)
    },
    { pinned: true },
  )
}
