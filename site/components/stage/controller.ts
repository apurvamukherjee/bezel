// The opening. One state, three things that show it: the page behind, the laptop, and the
// trackpad. Scrolling runs a finger around the trackpad; a visitor's own finger takes over
// whenever it's on the pad.
import { $, $$, clamp, type Edge, moveFinger, reduced, ring, ripple, drawInto, whenResized, whenSeen } from '../../lib/dom'
import { wirePad } from '../../lib/pad'
import { between, ease, whenScrolled } from '../../lib/scroll'
import { sound } from '../../lib/sound'
import { SCENES, type Scene } from './scenes'

const TRACKS = [
  { name: 'Right Edge', colour: '#f04a16', glow: '#ff8a5c' },
  { name: 'Sixteen Steps', colour: '#0c7f5d', glow: '#7be0b8' },
  { name: 'Round Corner', colour: '#bb1556', glow: '#ff8db8' },
]
const LEVELS = {
  volume: { edge: 'right', key: 'v', glyph: 'speaker', says: 'slide the right edge' },
  brightness: { edge: 'left', key: 'b', glyph: 'sun', says: 'slide the left edge' },
  keys: { edge: 'top', key: 'k', glyph: 'keys', says: 'slide the top edge' },
} as const
type LevelScene = keyof typeof LEVELS
const SCENE_OF = { right: 'volume', left: 'brightness', top: 'keys', bottom: 'tracks' } as const
const EDGE_DOES = { right: 'volume', left: 'brightness', top: 'the keyboard light', bottom: 'the next track' }
// Where each scene's colour comes in from: the edge or corner you touched.
const FROM: Record<Scene, [number, number]> = {
  volume: [1, 0], brightness: [-1, 0], keys: [0, -1], tracks: [0, 1], apps: [0, 1],
  mission: [-1, -1], mute: [1, -1], idle: [0, 1],
}
const MENU_APP: Record<Scene, string> = { idle: 'Finder', mission: 'Finder', apps: 'Finder', volume: 'Music', tracks: 'Music', mute: 'Music', brightness: 'Photos', keys: 'Notes' }
const APPS = ['Music', 'Safari', 'bezel', 'Design', 'Code', 'Apps']
// The finger's way along each edge, 0 to 1, in the pad's own space.
const PATH: Record<Edge, (u: number) => [number, number]> = {
  right: (u) => [0.945, 0.86 - 0.72 * u],
  left: (u) => [0.055, 0.86 - 0.72 * u],
  top: (u) => [0.13 + 0.74 * u, 0.09],
  bottom: (u) => [0.2 + 0.6 * u, 0.91],
}
type Quad = [x: number, y: number][]
// The render's own corners for the display and the trackpad, in its 860 x 800 frame.
const SCREEN: Quad = [[165.27, 26.54], [836.57, 48.08], [813.26, 492.91], [151.63, 457.31]]
const DECK: Quad = [[276.42, 627.66], [588.77, 647.03], [566.56, 742.34], [234.72, 720.19]]

export function stage(track: HTMLElement, signal: AbortSignal) {
  const root = $('.stage', track)
  const pad = $('.pad', root)
  const laptop = $('.laptop', root)
  const desktop = $('.desktop', root)
  const state = { scene: 'idle' as Scene, v: 9, b: 12, k: 6, track: 0, app: 0, spread: false, muted: false }
  const floods = Object.fromEntries($$('.flood', root).map((el) => [el.dataset.flood, el])) as Record<Scene, HTMLElement>
  const finger = $('.finger', pad)
  const deckFinger = $('.deck .finger', root)
  const [title, detail] = $$('.caption > *', pad)
  const hud = $('.hud', laptop)
  const pointer = $<SVGElement>('.pointer', root)
  const icons = $$('.switcher i, .icons i', root)
  let layer = 1
  let hudTimer = 0

  $('.screen', root).style.transform = quadMatrix(756, 491, SCREEN)
  $('.deck', root).style.transform = quadMatrix(650, 400, DECK)
  // Written straight onto the frame: Safari can miss a transform that hangs on an inherited property.
  const space = $('.space', laptop)
  const fit = () => {
    space.style.transform = `scale(${laptop.clientWidth / 860})`
    space.style.opacity = '1'
  }
  fit()
  whenResized(laptop, signal, fit)

  // ---------------------------------------------------------------- scenes
  function show(scene: Scene) {
    if (scene === state.scene) return
    const [x, y] = FROM[scene === 'idle' ? state.scene : scene]
    const flood = floods[scene]
    const inside = flood.firstElementChild!
    state.scene = scene
    root.dataset.scene = scene
    $('.menubar b', laptop).textContent = MENU_APP[scene]
    if (scene !== 'mission') spread(false)
    if (scene !== 'mute' && state.muted) mute(false)
    flood.style.zIndex = String(++layer)
    flood.classList.add('on')
    const settle = () => {
      if (state.scene !== scene) return
      for (const other of Object.values(floods)) other.classList.toggle('on', other === flood)
    }
    if (reduced()) return settle()
    // The window slides in and its content slides the other way, so the picture stands
    // still while its colour comes in from the edge. Only transforms move.
    const timing = { duration: 620, easing: 'cubic-bezier(.16, 1, .3, 1)' }
    const shift = (sign: number) => [{ transform: `translate(${sign * x * 100}%, ${sign * y * 100}%)` }, { transform: 'none' }]
    for (const el of [flood, inside]) for (const running of el.getAnimations()) running.cancel()
    flood.animate(shift(1), timing).onfinish = settle
    inside.animate(shift(-1), timing)
  }

  const say = (first: string, second: string) => {
    title.textContent = first
    detail.textContent = second
  }
  const feelStep = () => {
    ring(finger)
    sound.tick()
  }

  function flashHud(glyph: string, level: number) {
    drawInto($('svg', hud), glyph)
    hud.style.setProperty('--level', String(level))
    hud.classList.add('on')
    clearTimeout(hudTimer)
    hudTimer = window.setTimeout(() => hud.classList.remove('on'), 1300)
  }

  function setLevel(scene: LevelScene, value: number) {
    const { key, glyph, says, edge } = LEVELS[scene]
    const before = state[key]
    const level = (state[key] = clamp(value, 0, 16))
    root.style.setProperty(`--${key}`, String(level))
    root.style.setProperty('--at', String(level))
    show(scene)
    root.classList.toggle('dark', scene === 'brightness' && level < 9)
    const steps = `${Number.isInteger(level) ? level : level.toFixed(2)} of 16`
    say(says, steps)
    flashHud(glyph, level / 16)
    const slider = $(`.edge.${edge}`, pad)
    slider.setAttribute('aria-valuenow', String(Math.round(level)))
    slider.setAttribute('aria-valuetext', steps)
    sound.level(state.v / 16)
    if (level !== before) feelStep()
  }

  // ---------------------------------------------------------------- tracks and apps, along the bottom
  const sleeves = $$<SVGElement>('.sleeves svg', root)
  function setTrack(index: number, direction: number) {
    const { name, colour, glow } = TRACKS[index]
    const turned = index !== state.track
    state.track = index
    root.style.setProperty('--sleeve', colour)
    root.style.setProperty('--sleeve-glow', glow)
    drawInto($('.player .cover', root), `cover-${index}`)
    $('.player strong', root).textContent = name
    sleeves.forEach((sleeve, i) => sleeve.setAttribute('class', ['here', 'right', 'left'][(i - index + 3) % 3]))
    floods.tracks.classList.toggle('back', direction < 0)
    show('tracks')
    say('swipe the bottom edge', name)
    root.style.setProperty('--at', String(((index + 1) / 3) * 16))
    const slider = $('.edge.bottom', pad)
    slider.setAttribute('aria-valuenow', String(index + 1))
    slider.setAttribute('aria-valuetext', name)
    sound.track(index)
    if (turned) feelStep()
  }
  function setApp(index: number) {
    const moved = index !== state.app || state.scene !== 'apps'
    state.app = index
    show('apps')
    root.style.setProperty('--at', String(((index + 1) / APPS.length) * 16))
    icons.forEach((icon, i) => icon.classList.toggle('on', i % APPS.length === index))
    $('.switcher span', laptop).textContent = APPS[index]
    say('slide the bottom edge', `lift for ${APPS[index]}`)
    if (moved) feelStep()
  }

  // ---------------------------------------------------------------- corners
  function spread(on: boolean) {
    if (state.spread === on) return
    state.spread = on
    for (const el of [desktop, floods.mission]) el.classList.toggle('spread', on)
  }
  function mute(on: boolean) {
    state.muted = on
    root.classList.toggle('hush', on)
    sound.level(on ? 0 : state.v / 16)
  }
  const corners = {
    'top-left': {
      scene: 'mission' as const,
      is: () => state.spread,
      set: spread,
      says: ['Mission Control', 'back to one desktop'],
    },
    'top-right': {
      scene: 'mute' as const,
      is: () => state.muted,
      set(on: boolean) {
        mute(on)
        flashHud(on ? 'speaker-off' : 'speaker', on ? 0 : state.v / 16)
      },
      says: ['muted', 'sound back on'],
    },
  }
  function setCorner(which: keyof typeof corners, on: boolean) {
    const { scene, is, set, says } = corners[which]
    const before = is()
    show(scene)
    root.style.setProperty('--at', '0')
    if (before === on && is() === on) return
    ripple(pad, which)
    set(on)
    say('double-tapped', says[on ? 0 : 1])
    sound.tick()
  }

  // ---------------------------------------------------------------- the trackpad, by hand
  let sliding = false
  const liftFingers = () => {
    finger.classList.remove('on')
    deckFinger.classList.remove('on')
  }
  const point = (u: number, v: number, down?: boolean) => {
    moveFinger(finger, u, v, down)
    moveFinger(deckFinger, u, v, down)
  }
  wirePad(pad, signal, {
    corners: ['top-left', 'top-right'],
    swipes: ['bottom'],
    on: {
      begin(edge) {
        sliding = true
        if (edge === 'bottom') return
        const scene = SCENE_OF[edge]
        setLevel(scene, state[LEVELS[scene].key])
      },
      step(edge, steps, fine) {
        if (edge === 'bottom') return
        const scene = SCENE_OF[edge]
        const { key } = LEVELS[scene]
        const before = state[key]
        setLevel(scene, before + steps * (fine ? 0.25 : 1))
        if (state[key] !== before) navigator.vibrate?.(5)
      },
      swipe(_edge, direction) {
        setTrack((state.track + direction + 3) % 3, direction)
        navigator.vibrate?.(9)
      },
      end: () => (sliding = false),
      tap(which) {
        ripple(pad, which)
        say('once more', which === 'top-left' ? 'double-tap for Mission Control' : 'double-tap to mute')
      },
      doubleTap(which) {
        if (which === 'top-left' || which === 'top-right') setCorner(which, state.scene === corners[which].scene ? !corners[which].is() : true)
      },
      point(u, v, down) {
        point(u, v, down)
        // Away from the edges the pad is still a trackpad. While an edge slides, the pointer stays put.
        if (!sliding && u > 0.14 && u < 0.86 && v > 0.2 && v < 0.8) {
          pointer.style.opacity = '1'
          pointer.style.transform = `translate(${((u - 0.14) / 0.72) * 740}px, ${((v - 0.2) / 0.6) * 470}px)`
        }
      },
      leave: liftFingers,
    },
  })
  pad.addEventListener(
    'pointerover',
    (event) => {
      const edge = (event.target as Element).closest<HTMLElement>('.edge')?.dataset.edge as Edge | undefined
      if (!edge || sliding || state.scene === SCENE_OF[edge]) return
      say(edge === 'bottom' ? 'swipe this edge' : 'slide this edge', `for ${EDGE_DOES[edge]}`)
    },
    { signal },
  )

  // ---------------------------------------------------------------- the trackpad, by scrolling
  const slide = (scene: LevelScene, low: number, high: number) => (t: number) => {
    const level = low + (high - low) * ease(between(t, 0.06, 0.8))
    point(...PATH[LEVELS[scene].edge](level / 16), t < 0.86)
    if (state.scene !== scene || Math.round(level) !== state[LEVELS[scene].key]) setLevel(scene, Math.round(level))
  }
  const tap = (which: keyof typeof corners, u: number) => (t: number) => {
    point(u, 0.12, (t > 0.12 && t < 0.18) || (t > 0.24 && t < 0.3))
    if (state.scene !== corners[which].scene) say(which === 'top-left' ? 'double-tap the top left' : 'double-tap the top right', 'corner')
    setCorner(which, t > 0.27)
  }
  const play: Record<Scene, (t: number) => void> = {
    idle() {
      show('idle')
      root.style.setProperty('--at', '16')
      say('slide along an edge', 'or keep scrolling')
      liftFingers()
    },
    volume: slide('volume', 2, 16),
    brightness: slide('brightness', 1, 16),
    keys: slide('keys', 0, 16),
    tracks(t) {
      const index = t < 0.24 ? 0 : t < 0.64 ? 1 : 2
      const [from, to] = t < 0.44 ? [0.08, 0.36] : [0.48, 0.76]
      point(...PATH.bottom(ease(between(t, from, to))), t > from && t < to)
      if (state.scene !== 'tracks' || index !== state.track) setTrack(index, index >= state.track ? 1 : -1)
    },
    apps(t) {
      const along = ease(between(t, 0.08, 0.8))
      const index = Math.round(along * (APPS.length - 1))
      point(...PATH.bottom(along), t < 0.86)
      if (state.scene !== 'apps' || index !== state.app) setApp(index)
    },
    mission: tap('top-left', 0.075),
    mute: tap('top-right', 0.925),
  }
  const length = SCENES.reduce((sum, scene) => sum + scene.length, 0)
  whenScrolled(
    track,
    signal,
    (progress) => {
      let left = progress * length
      const scene = SCENES.find((beat) => (left -= beat.length) < 0) ?? SCENES[SCENES.length - 1]
      play[scene.name](clamp(1 + left / scene.length, 0, 1))
    },
    { pinned: true },
  )
  whenSeen(root, signal, (seen) => {
    root.classList.toggle('live', seen)
    sound.near(seen)
  })
}

/** The CSS matrix that lays a w x h box onto four points, clockwise from the top left. */
function quadMatrix(w: number, h: number, [a, b, c, d]: Quad) {
  const dx1 = b[0] - c[0], dx2 = d[0] - c[0], sx = a[0] - b[0] + c[0] - d[0]
  const dy1 = b[1] - c[1], dy2 = d[1] - c[1], sy = a[1] - b[1] + c[1] - d[1]
  const det = dx1 * dy2 - dx2 * dy1
  const g = (sx * dy2 - dx2 * sy) / det, i = (dx1 * sy - sx * dy1) / det
  const m = [
    (b[0] - a[0] + g * b[0]) / w, (b[1] - a[1] + g * b[1]) / w, 0, g / w,
    (d[0] - a[0] + i * d[0]) / h, (d[1] - a[1] + i * d[1]) / h, 0, i / h,
    0, 0, 1, 0, a[0], a[1], 0, 1,
  ]
  return `matrix3d(${m.map((n) => +n.toFixed(8)).join()})`
}
