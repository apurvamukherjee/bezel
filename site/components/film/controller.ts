// The trailer, run from a trackpad the way a film on a Mac is: volume, brightness, seek.
import { $, $$, clamp, moveFinger, ring, ripple, drawInto, whenSeen } from '../../lib/dom'
import { wirePad } from '../../lib/pad'
import { play, prefersStill } from '../../lib/play'
import { SECONDS } from './chapters'

export function film(root: HTMLElement, signal: AbortSignal) {
  const video = $<HTMLVideoElement>('video', root)
  const pad = $('.pad', root)
  const finger = $('.finger', pad)
  const hud = $('.hud', root)
  const tap = $('[data-tap]', pad)
  const [title, detail] = $$('.caption > *', pad)
  const chapters = $$('.chapters button', root)
  const state = { v: 0, b: 16, restore: 9 }
  let timer = 0
  let held = false // paused by hand, so scrolling back doesn't start it again

  const slider = (edge: string, now: number, text: string) => {
    const el = $(`.edge.${edge}`, pad)
    el.setAttribute('aria-valuenow', String(Math.round(now)))
    el.setAttribute('aria-valuetext', text)
  }
  function show(glyph: string, level: number) {
    drawInto($('svg', hud), glyph)
    hud.style.setProperty('--level', String(level / 16))
    hud.classList.add('on')
    clearTimeout(timer)
    timer = window.setTimeout(() => hud.classList.remove('on'), 1300)
  }
  async function start() {
    if (await play(video)) return
    if (state.v > 0) {
      title.textContent = 'click once for sound'
      detail.textContent = 'your browser asks for it'
    }
  }
  function setVolume(level: number) {
    state.v = clamp(level, 0, 16)
    root.style.setProperty('--v', String(state.v))
    video.volume = state.v / 16
    // iOS ignores volume, so silence has to come from muted.
    video.muted = state.v === 0
    title.textContent = state.v ? 'volume' : 'muted'
    detail.textContent = `${state.v} of 16`
    slider('right', state.v, `${state.v} of 16`)
    show(state.v ? 'speaker' : 'speaker-off', state.v)
    // Browsers pause a film that gains sound without a click behind it.
    if (state.v && !held) void start()
  }
  function setBrightness(level: number) {
    state.b = clamp(level, 0, 16)
    root.style.setProperty('--b', String(state.b))
    title.textContent = 'brightness'
    detail.textContent = `${state.b} of 16`
    slider('left', state.b, `${state.b} of 16`)
    show('sun', state.b)
  }
  function seek(seconds: number) {
    video.currentTime = clamp(seconds, 0, SECONDS - 0.1)
    title.textContent = 'seek'
    detail.textContent = `0:${String(Math.floor(video.currentTime)).padStart(2, '0')}`
  }

  wirePad(pad, signal, {
    edges: ['right', 'left', 'top'],
    corners: ['top-right'],
    on: {
      step(edge, steps, fine) {
        if (!fine) ring(finger)
        if (edge === 'right') setVolume(state.v + (fine ? steps / 4 : steps))
        else if (edge === 'left') setBrightness(state.b + (fine ? steps / 4 : steps))
        else seek(video.currentTime + (steps * SECONDS) / (fine ? 64 : 16))
      },
      tap: (corner) => ripple(pad, corner),
      doubleTap(corner) {
        ripple(pad, corner)
        if (state.v) state.restore = state.v
        setVolume(state.v ? 0 : state.restore)
      },
      point: (u, v, down) => moveFinger(finger, u, v, down),
      leave: () => finger.classList.remove('on'),
    },
  })
  // A real click may bring the sound that a glide could not.
  pad.addEventListener('click', () => state.v > 0 && video.muted && setVolume(state.v), { signal })

  function toggle() {
    held = !video.paused
    if (held) video.pause()
    else void start()
  }
  tap.addEventListener('click', toggle, { signal })
  video.addEventListener('click', toggle, { signal })
  for (const event of ['play', 'pause']) video.addEventListener(event, () => ($('span', tap).textContent = `tap to ${video.paused ? 'play' : 'pause'}`), { signal })
  video.addEventListener(
    'timeupdate',
    () => {
      const now = video.currentTime
      root.style.setProperty('--k', String((now / SECONDS) * 16))
      slider('top', (now / SECONDS) * 16, `${Math.round(now)} seconds`)
      const here = chapters.findLastIndex((chapter) => Number(chapter.dataset.at) <= now)
      chapters.forEach((chapter, index) => chapter.setAttribute('aria-current', String(index === here)))
    },
    { signal },
  )
  for (const chapter of chapters) {
    chapter.addEventListener(
      'click',
      () => {
        held = false
        video.currentTime = Number(chapter.dataset.at)
        void start()
      },
      { signal },
    )
  }

  // It starts by itself only where there's room to watch it, and never past the window's edge.
  whenSeen(
    video,
    signal,
    (seen) => {
      if (!seen) video.pause()
      else if (!held && !prefersStill() && innerWidth >= 900) void start()
    },
    { threshold: 0.5 },
  )
  signal.addEventListener('abort', () => clearTimeout(timer))
}
