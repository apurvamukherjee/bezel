// Every action a corner can have, on a small desktop that does them.
import { $, $$, type Corner, moveFinger, ripple, drawInto, whenSeen } from '../../lib/dom'
import { wirePad } from '../../lib/pad'
import { type Action, nameOf } from './actions'

const OUTPUTS = ['Headphones', 'Speakers', 'Living Room']
const SONGS = ['Right Edge', 'Sixteen Steps', 'Round Corner']
// States that a second double-tap takes back, and that push each other aside.
const SPREADS = ['spread', 'apart', 'away']
const COVERS = ['spotlight', 'screenshot', 'lockScreen', 'sleepDisplay']

export function corners(root: HTMLElement, signal: AbortSignal) {
  const mini = $('.mini', root)
  const windows = $('.windows', mini)
  const pad = $('.pad', root)
  const hud = $('.hud', mini)
  const finger = $('.finger', pad)
  const inputs = $$<HTMLInputElement>('.actions input', root)
  const chosen: Partial<Record<Corner, Action>> = { 'top-left': 'missionControl', 'top-right': 'mute' }
  const held = { mute: false, muteMic: false, playPause: true }
  let current: Corner = 'top-left'
  let output = 0
  let song = 0
  let timer = 0

  function choose(corner: Corner) {
    current = corner
    for (const button of $$('[data-corner]', pad)) button.setAttribute('aria-pressed', String(button.dataset.corner === corner))
    for (const input of inputs) input.checked = chosen[corner] === input.value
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
  const spread = (state: string) => () => toggle(windows, state, SPREADS)
  const open = (title: string) => () => {
    windows.classList.remove(...SPREADS)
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
    nextTrack() {
      song = (song + 1) % SONGS.length
      $('.tune strong', mini).textContent = SONGS[song]
      drawInto($('.tune > svg', mini), `cover-${song}`)
    },
    spotlight: cover('spotlight'),
    screenshot: cover('screenshot'),
    lockScreen: cover('lockScreen'),
    sleepDisplay: cover('sleepDisplay'),
    shortcut: () => flash('sun', { text: 'Shortcut ran' }),
    openApp: open('Notes'),
    openLink: open('example.com'),
  }

  function fire(corner: Corner) {
    const action = chosen[corner]
    ripple(pad, corner)
    // A dark or locked screen comes back whatever the corner does.
    if (mini.classList.contains('sleepDisplay') || mini.classList.contains('lockScreen')) mini.classList.remove(...COVERS)
    else if (action) perform[action]()
    $('.caption b', pad).textContent = action ? nameOf(action) : 'pick an action'
  }

  // Picking an action gives it to the corner in hand and shows it once.
  for (const input of inputs) {
    input.addEventListener(
      'change',
      () => {
        const action = input.value as Action
        chosen[current] = action
        $(`[data-corner=${current}] span`, pad).textContent = nameOf(action)
        mini.classList.remove(...COVERS)
        windows.classList.remove(...SPREADS)
        fire(current)
      },
      { signal },
    )
  }

  wirePad(pad, signal, {
    edges: [],
    corners: ['top-left', 'top-right', 'bottom-left', 'bottom-right'],
    on: {
      tap(corner) {
        choose(corner)
        ripple(pad, corner)
      },
      doubleTap(corner) {
        choose(corner)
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
