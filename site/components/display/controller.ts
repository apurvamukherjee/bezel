// The browser window as the display. Scrolling slides a finger along each edge of the
// trackpad in turn, and the same edge of the window swells to hold the level, as it does
// in the app (Sources/Bezel/Feedback/EdgeHUD.swift).
import { $, $$, clamp, drawInto, type Edge, moveFinger, PATH, ring, whenResized, whenSeen } from '../../lib/dom'
import { wirePad } from '../../lib/pad'
import { between, ease, whenScrolled } from '../../lib/scroll'
import { sound } from '../../lib/sound'

type Side = Exclude<Edge, 'bottom'>
const SIDES: Side[] = ['right', 'left', 'top']
const GLYPH = { right: 'speaker', left: 'sun', top: 'keys' }
const SAYS = { right: 'volume', left: 'brightness', top: 'keyboard light' }
/** How long a level stays once the finger has lifted, in milliseconds. */
const LINGER = 800

export function display(track: HTMLElement, signal: AbortSignal) {
  const scene = $('.wall', track)
  const pad = $('.pad', scene)
  const finger = $('.finger', pad)
  const hud = $('.hud', scene)
  const [title, detail] = $$('.caption > *', pad)
  const level: Record<Side, number> = { right: 0.3, left: 1, top: 0 }
  let onEdge = true
  let out: Edge | null = null
  let timer = 0
  const say = (what: string, how: string) => {
    title.textContent = what
    detail.textContent = how
  }

  /** Brings one edge of the window out, and sends any other back. */
  function swell(edge: Edge | null) {
    clearTimeout(timer)
    if (edge === out) return
    if (out) $(`.swell.${out}`, scene).classList.remove('out')
    out = edge
    if (edge && onEdge) $(`.swell.${edge}`, scene).classList.add('out')
    // macOS shows levels in its own corner, and nothing at all for a new track.
    hud.classList.toggle('on', !onEdge && edge !== null && edge !== 'bottom')
  }
  function letGo() {
    clearTimeout(timer)
    timer = window.setTimeout(() => swell(null), LINGER)
  }

  function draw(edge: Side) {
    const says = `${Math.round(level[edge] * 100)} %`
    const slider = $(`[role=slider][data-edge=${edge}]`, pad)
    scene.style.setProperty(`--${edge}`, level[edge].toFixed(4))
    $(`.swell.${edge} span`, scene).textContent = says
    slider.setAttribute('aria-valuenow', String(Math.round(level[edge] * 100)))
    slider.setAttribute('aria-valuetext', says)
    return says
  }
  /** Sets a level and shows it, ticking on each sixteenth as the trackpad would. */
  function set(edge: Side, value: number) {
    const step = Math.round(level[edge] * 16)
    level[edge] = clamp(value, 0, 1)
    say(SAYS[edge], draw(edge))
    drawInto($('svg', hud), GLYPH[edge])
    hud.style.setProperty('--level', String(level[edge]))
    if (edge === 'right') sound.level(level.right)
    swell(edge)
    if (Math.round(level[edge] * 16) === step) return
    ring(finger)
    sound.tick()
  }
  function skip(direction: number) {
    const says = direction > 0 ? 'Next track' : 'Previous track'
    const shown = $('.swell.bottom', scene)
    shown.classList.toggle('back', direction < 0)
    $('b', shown).textContent = says
    say('track', says.toLowerCase())
    swell('bottom')
    ring(finger)
    sound.tick()
  }

  // The menu is this window's notch: the top edge swells out from behind it.
  const menu = $('.pill')
  const fit = () => scene.style.setProperty('--pill', `${menu.offsetWidth}px`)
  fit()
  whenResized(menu, signal, fit)

  // ---------------------------------------------------------------- by hand
  wirePad(pad, signal, {
    swipes: (edge) => edge === 'bottom',
    // macOS moves in sixteenths; on the edge of the screen a level follows the finger in quarters of those.
    count: () => (onEdge ? 64 : 16),
    on: {
      step: (edge, steps, fine) => edge !== 'bottom' && set(edge, level[edge] + steps / ((onEdge ? 64 : 16) * (fine ? 4 : 1))),
      swipe: (_, direction) => skip(direction),
      begin: (edge) => edge !== 'bottom' && set(edge, level[edge]),
      end: letGo,
      point: (u, v, down) => moveFinger(finger, u, v, down),
      leave: () => finger.classList.remove('on'),
    },
  })
  for (const input of $$<HTMLInputElement>('.either input', scene)) {
    input.addEventListener(
      'change',
      () => {
        const edge = out && out !== 'bottom' ? out : 'right'
        swell(null)
        onEdge = input.value === 'edge'
        scene.dataset.style = input.value
        // Whichever was picked shows itself.
        set(edge, level[edge])
        letGo()
      },
      { signal },
    )
  }

  // ---------------------------------------------------------------- by scrolling
  /** From one level to another, with the finger covering as much of its edge. */
  const slide = (edge: Side, from: number, to: number, start: number, end: number) => (t: number) => {
    const along = ease(between(t, 0.12, 0.84))
    moveFinger(finger, ...PATH[edge](start + (end - start) * along), t > 0.08 && t < 0.9)
    set(edge, from + (to - from) * along)
  }
  const SCENES: { until: number; play: (t: number) => void }[] = [
    { until: 0.3, play: slide('right', 0.3, 0.86, 0.3, 0.86) },
    { until: 0.56, play: slide('left', 1, 0.3, 0.86, 0.24) },
    { until: 0.78, play: slide('top', 0, 0.75, 0.1, 0.8) },
    {
      until: 1,
      play(t) {
        // The light comes back while the last edge has its turn.
        level.left = 0.3 + 0.7 * ease(between(t, 0, 0.5))
        draw('left')
        moveFinger(finger, ...PATH.bottom(ease(between(t, 0.12, 0.6))), t > 0.08 && t < 0.7)
        if (t < 0.22) swell(null)
        else if (out !== 'bottom') skip(1)
      },
    },
  ]
  const START = 0.03
  whenScrolled(
    track,
    signal,
    (progress) => {
      if (progress <= START) {
        swell(null)
        finger.classList.remove('on')
        say('slide an edge', 'and watch this window')
        return
      }
      const at = SCENES.findIndex(({ until }) => progress <= until)
      SCENES[at].play(between(progress, at ? SCENES[at - 1].until : START, SCENES[at].until))
    },
    { pinned: true },
  )

  // The tune moves here from the opening, once this has really been on screen.
  let here = false
  whenSeen(
    scene,
    signal,
    (seen) => {
      if (seen !== here) sound.near(seen)
      here = seen
      if (!seen) swell(null)
    },
    { threshold: 0.5 },
  )
  for (const edge of SIDES) draw(edge)
}
