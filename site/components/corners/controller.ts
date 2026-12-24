// Every action a corner can have, on a small desktop that does them.
import { $, $$, type Corner, moveFinger, ripple, drawInto, whenSeen } from '../../lib/dom'
import { wirePad } from '../../lib/pad'
import { type Action, nameOf } from './actions'

type Gesture = 'tap' | 'hold'

const OUTPUTS = ['Headphones', 'Speakers', 'Living Room']
const SONGS = ['Right Edge', 'Sixteen Steps', 'Round Corner']
// States that a second double-tap takes back, and that push each other aside.
const SPREADS = ['spread', 'apart', 'away']
const COVERS = ['spotlight', 'emoji', 'screenshot', 'copyArea', 'lockScreen', 'sleepDisplay']
const SNAPS = ['fill', 'half-left', 'half-right']

export function corners(root: HTMLElement, signal: AbortSignal) {
  const mini = $('.mini', root)
  const windows = $('.windows', mini)
  const pad = $('.pad', root)
  const hud = $('.hud', mini)
  const finger = $('.finger', pad)
  const inputs = $$<HTMLInputElement>('.actions input', root)
  const gestures = $$<HTMLInputElement>('.gesture input', root)
  const chosen: Record<Gesture, Partial<Record<Corner, Action>>> = { tap: { 'top-left': 'missionControl', 'top-right': 'mute' }, hold: { 'bottom-right': 'keepAwake' } }
  const held = { mute: false, muteMic: false, playPause: true, keepAwake: false }
  let current: Corner = 'top-left'
  let gesture: Gesture = 'tap'
  let output = 0
  let song = 0
  let timer = 0

  function choose(corner: Corner, by = gesture) {
    current = corner
    gesture = by
    for (const input of gestures) input.checked = input.value === by
    for (const button of $$('[data-corner]', pad)) button.setAttribute('aria-pressed', String(button.dataset.corner === corner))
    for (const input of inputs) input.checked = chosen[by][corner] === input.value
  }
  function flash(glyph: string, { level, text = '' }: { level?: number; text?: string }) {
    drawInto($('svg', hud), glyph)
    hud.classList.toggle('named', Boolean(text))
    $('span', hud).textContent = text
    if (level !== undefined) hud.style.setProperty('--level', String(level))
    hud.classList.add('on')
    clearTimeout(timer)
    timer = window.setTimeout(() => hud.classList.remove('on'), 1500)
  }
  const toggle = (el: HTMLElement, state: string, states: string[]) => {
    const on = !el.classList.contains(state)
    el.classList.remove(...states)
    el.classList.toggle(state, on)
  }
  const cover = (state: string) => () => toggle(mini, state, COVERS)
  const spread = (state: string) => () => {
    windows.classList.remove(...SNAPS)
    toggle(windows, state, SPREADS)
  }
  const snap = (state: string) => () => {
    windows.classList.remove(...SPREADS)
    toggle(windows, state, SNAPS)
  }
  const play = (by: number) => () => {
    song = (song + by + SONGS.length) % SONGS.length
    $('.tune strong', mini).textContent = SONGS[song]
    drawInto($('.tune > svg', mini), `cover-${song}`)
  }
  const open = (title: string) => () => {
    windows.classList.remove(...SPREADS, ...SNAPS)
    $('.page strong', mini).textContent = title
    $('.page small', mini).textContent = 'opened from a corner'
    mini.classList.remove('opened')
    requestAnimationFrame(() => mini.classList.add('opened'))
  }
  const perform: Record<Action, () => void> = {
    missionControl: spread('spread'),
    appWindows: spread('apart'),
    showDesktop: spread('away'),
    mute() {
      held.mute = !held.mute
      flash(held.mute ? 'speaker-off' : 'speaker', { level: held.mute ? 0 : 0.6 })
    },
    muteMic() {
      held.muteMic = !held.muteMic
      flash('mic-off', { text: held.muteMic ? 'Microphone off' : 'Microphone on' })
    },
    switchOutput() {
      output = (output + 1) % OUTPUTS.length
      flash('speaker', { text: OUTPUTS[output] })
    },
    playPause() {
      held.playPause = !held.playPause
      $('.tune small', mini).textContent = held.playPause ? 'playing' : 'paused'
    },
    nextTrack: play(1),
    previousTrack: play(-1),
    spotlight: cover('spotlight'),
    emoji: cover('emoji'),
    fillWindow: snap('fill'),
    leftHalf: snap('half-left'),
    rightHalf: snap('half-right'),
    screenshot: cover('screenshot'),
    copyArea: cover('copyArea'),
    keepAwake() {
      held.keepAwake = !held.keepAwake
      flash(held.keepAwake ? 'cup' : 'moon', { text: held.keepAwake ? 'Staying awake' : 'Sleeping as usual' })
    },
    darkMode: () => mini.classList.toggle('light'),
    lockScreen: cover('lockScreen'),
    sleepDisplay: cover('sleepDisplay'),
    keys: () => flash('command', { text: '⌘ ⇧ T' }),
    shortcut: () => flash('layers', { text: 'Shortcut ran' }),
    openApp: open('Notes'),
    openLink: open('example.com'),
  }

  function fire(corner: Corner) {
    const action = chosen[gesture][corner]
    ripple(pad, corner)
    // A dark or locked screen comes back whatever the corner does.
    if (mini.classList.contains('sleepDisplay') || mini.classList.contains('lockScreen')) mini.classList.remove(...COVERS)
    else if (action) perform[action]()
    $('.caption b', pad).textContent = action ? nameOf(action) : 'pick an action'
    $('.caption span', pad).textContent = gesture === 'tap' ? 'double-tapped' : 'held'
  }

  // Picking an action gives it to the corner in hand and shows it once.
  for (const input of inputs) {
    input.addEventListener(
      'change',
      () => {
        const action = input.value as Action
        chosen[gesture][current] = action
        $(`[data-corner=${current}] ${gesture === 'tap' ? 'span' : 'em'}`, pad).textContent = nameOf(action)
        mini.classList.remove(...COVERS)
        windows.classList.remove(...SPREADS, ...SNAPS)
        fire(current)
      },
      { signal },
    )
  }

  for (const input of gestures) input.addEventListener('change', () => choose(current, input.value as Gesture), { signal })

  wirePad(pad, signal, {
    edges: [],
    corners: ['top-left', 'top-right', 'bottom-left', 'bottom-right'],
    on: {
      tap(corner) {
        choose(corner)
        ripple(pad, corner)
      },
      // Enter on a corner does whichever gesture is being chosen for.
      doubleTap(corner, typed) {
        choose(corner, typed ? gesture : 'tap')
        fire(corner)
      },
      hold(corner) {
        choose(corner, 'hold')
        fire(corner)
      },
      point: (u, v, down) => moveFinger(finger, u, v, down),
      leave: () => finger.classList.remove('on'),
    },
  })

  // The windows spread as the desktop comes into view, and settle once it's gone.
  let touched = false
  root.addEventListener('pointerdown', () => (touched = true), { signal })
  whenSeen(mini, signal, (seen) => !touched && windows.classList.toggle('spread', seen), { threshold: 0.6 })
}
