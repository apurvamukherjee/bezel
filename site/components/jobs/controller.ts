// The app's settings, as the trackpad they set: pick an edge, give it a job, slide it.
// Scrolling goes through a few apps, each with rules of its own.
import { $, $$, clamp, drawInto, type Edge, moveFinger, PATH, ring } from '../../lib/dom'
import { wirePad } from '../../lib/pad'
import { EDGES } from '../../lib/recognizer'
import { between, ease, whenScrolled } from '../../lib/scroll'
import { sound } from '../../lib/sound'
import { type Job, JOBS, type Place, PLACES, type Rule } from './list'

const APPS = ['Music', 'Safari', 'Notes', 'Photos', 'Code']
const TABS = ['Releases', 'Recipes', 'Trains', 'Mail', 'Maps', 'Notes', 'Weather']
const DESKTOPS = 4

export function jobs(track: HTMLElement, signal: AbortSignal) {
  const root = $('.jobs', track)
  const pad = $('.pad', root)
  const finger = $('.finger', pad)
  const [says, does] = $$('.caption > *', pad)
  const places = $$<HTMLInputElement>('.places input', root)
  const choices = $$<HTMLInputElement>('.choices input', root)
  const reverse = $<HTMLInputElement>('.reverse input', root)
  const alone = $<HTMLInputElement>('.alone input', root)
  const rules: Record<Place, Rule> = structuredClone(PLACES)
  const reversed = new Set<Edge>()
  // Where each job stands, for the ones that stand somewhere.
  const at: Partial<Record<Job, number>> = { volume: 5, brightness: 12, keyboardLight: 6, microphone: 8, apps: 0, desktops: 0, tabs: 0, zoom: 3 }
  const most: Partial<Record<Job, number>> = { volume: 16, brightness: 16, keyboardLight: 16, microphone: 16, apps: APPS.length - 1, desktops: DESKTOPS - 1, tabs: TABS.length - 1, zoom: 8 }
  let place: Place = 'everywhere'
  let edge: Edge = 'right'
  let edited = false

  /** The job an edge has here: its own, else what bezel knows of the app, else the one from everywhere. */
  function jobOf(edge: Edge): Job {
    const { jobs, builtIn } = rules[place]
    return jobs[edge] ?? (edge === 'top' ? builtIn : undefined) ?? rules.everywhere.jobs[edge] ?? 'nothing'
  }
  const say = (what: string, how: string) => {
    says.textContent = what
    does.textContent = how
  }

  function draw() {
    const { jobs, rests = false } = rules[place]
    for (const side of EDGES) {
      const job = jobOf(side)
      const { name, glyph, colour } = JOBS[job]
      const own = place === 'everywhere' || Boolean(jobs[side])
      const tag = $(`[data-pick=${side}]`, pad)
      const zone = $(`[role=slider][data-edge=${side}]`, pad)
      drawInto($('svg', tag), glyph)
      $('span', tag).textContent = name
      tag.classList.toggle('own', own)
      tag.setAttribute('aria-pressed', String(side === edge))
      tag.setAttribute('aria-label', `${side} edge: ${name}`)
      zone.setAttribute('aria-label', `${side} edge: ${name}`)
      zone.style.setProperty('--lit', job === 'nothing' ? '#55555c' : colour)
      zone.style.setProperty('--at', String(rail(job)))
    }
    root.classList.toggle('rests', rests)
    root.classList.toggle('in-app', place !== 'everywhere')
    alone.checked = rests
    reverse.checked = reversed.has(edge)
    for (const input of places) input.checked = input.value === place
    const chosen = jobs[edge] ?? 'same'
    for (const input of choices) input.checked = input.value === chosen
    $('.choices legend b', root).textContent = `${edge} edge`
  }
  /** Sixteenths of its rail that are lit. A job that only goes back and forth lights all of it. */
  const rail = (job: Job) => (job in at ? (at[job]! / most[job]!) * 16 : 16)

  /** One slide's worth of a job, in words. */
  function act(job: Job, by: number): [what: string, how: string] {
    const { name } = JOBS[job]
    if (job in at) at[job] = clamp(at[job]! + by, 0, most[job]!)
    const now = at[job] ?? 0
    switch (job) {
      case 'apps':
        return [APPS[now], name]
      case 'tabs':
        return [TABS[now], name]
      case 'desktops':
        return [`desktop ${now + 1}`, name]
      case 'zoom':
        return [`${Math.round(100 * 1.25 ** (now - 3))} %`, name]
      case 'tracks':
        return [by > 0 ? 'next' : 'previous', name]
      case 'arrows':
        return [by > 0 ? '→' : '←', name]
      case 'undo':
        return [by > 0 ? 'redo' : 'undo', by > 0 ? 'slide forward' : 'slide back']
      case 'keys':
        return [by > 0 ? '⌘ ]' : '⌘ [', name]
      case 'nothing':
        return ['nothing', 'this edge is left alone']
      default:
        return [`${Math.round((now / 16) * 100)} %`, name]
    }
  }
  function slide(side: Edge, by: number) {
    if (rules[place].rests || !by) return
    const job = jobOf(side)
    say(...act(job, reversed.has(side) ? -by : by))
    $(`[role=slider][data-edge=${side}]`, pad).style.setProperty('--at', String(rail(job)))
    if (job === 'nothing') return
    ring(finger)
    sound.tick()
  }
  function pick(side: Edge) {
    edge = side
    draw()
  }
  function rest() {
    if (rules[place].rests) say('left alone', 'the trackpad is only a trackpad here')
    else say('slide an edge', 'or give it another job')
  }
  function go(to: Place) {
    place = to
    draw()
    rest()
  }

  // ---------------------------------------------------------------- by hand
  const on = (inputs: HTMLInputElement[], changed: (input: HTMLInputElement) => void) => {
    for (const input of inputs) input.addEventListener('change', () => changed(input), { signal })
  }
  on(places, (input) => go(input.value as Place))
  on(choices, ({ value }) => {
    edited = true
    if (value === 'same') delete rules[place].jobs[edge]
    else rules[place].jobs[edge] = value as Job
    rules[place].rests = false
    draw()
    say(JOBS[jobOf(edge)].name, `slide the ${edge} edge`)
  })
  on([reverse], () => {
    if (reverse.checked) reversed.add(edge)
    else reversed.delete(edge)
  })
  on([alone], () => {
    edited = true
    rules[place].rests = alone.checked
    go(place)
  })
  for (const tag of $$('[data-pick]', pad)) tag.addEventListener('click', () => pick(tag.dataset.pick as Edge), { signal })
  wirePad(pad, signal, {
    band: 6,
    swipes: (side) => jobOf(side) === 'tracks',
    count: (side) => JOBS[jobOf(side)].steps,
    on: {
      begin: pick,
      step: slide,
      swipe: slide,
      point: (u, v, down) => moveFinger(finger, u, v, down),
      leave: () => finger.classList.remove('on'),
    },
  })

  // ---------------------------------------------------------------- by scrolling
  const SCENES: { until: number; place: Place; edge: Edge; job?: Job; from: number; to: number }[] = [
    { until: 0.2, place: 'everywhere', edge: 'right', from: 0.2, to: 0.8 },
    { until: 0.42, place: 'everywhere', edge: 'right', job: 'zoom', from: 0.2, to: 0.8 },
    { until: 0.64, place: 'safari', edge: 'left', from: 0.75, to: 0.25 },
    { until: 0.86, place: 'preview', edge: 'bottom', from: 0.15, to: 0.85 },
    { until: 1, place: 'terminal', edge: 'right', from: 0.2, to: 0.8 },
  ]
  let scene = -1
  let slid = 0
  whenScrolled(
    track,
    signal,
    (progress) => {
      const now = SCENES.findIndex(({ until }) => progress <= until)
      const { place: to, edge: side, job, from, to: end } = SCENES[now]
      if (now !== scene) {
        // Going back up, a slide starts where it ended.
        slid = now < scene ? 1 : 0
        scene = now
        edge = side
        // The right edge takes another job for one scene, unless someone has given it theirs.
        if (!edited) rules.everywhere.jobs.right = job ?? 'volume'
        go(to)
        if (now === 1) say(JOBS[jobOf(side)].name, 'now on the right edge')
      }
      const start = now ? SCENES[now - 1].until : 0
      const t = between(progress, start, SCENES[now].until)
      const along = ease(between(t, 0.3, 0.86))
      moveFinger(finger, ...PATH[side](from + (end - from) * along), t > 0.24 && t < 0.9)
      finger.classList.toggle('on', t > 0.12)
      // The part of a full slide that takes: every step of the job, less for a track.
      const count = JOBS[jobOf(side)].steps
      const steps = Math.round(along * count) - Math.round(slid * count)
      slid = along
      if (steps) slide(side, end > from ? steps : -steps)
    },
    { pinned: true },
  )
}
