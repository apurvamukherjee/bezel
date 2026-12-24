// Turns a drawn trackpad into a working one. A mouse or a real trackpad only has to
// glide along an edge, with no button held, because that is how the app feels. Touch
// works as it would on glass, and every edge is also a slider for the keyboard.
import type { Corner, Edge } from './dom'
import { EDGES, EdgeRecognizer, type Gesture, HOLD_TIME, type Point, StepMapper, SURFACE, SWIPE_DISTANCE } from './recognizer'

// A pointer on a page is coarser than a finger on glass, so the bands are a little wider
// than the app's 6 mm, and never thinner than this many pixels.
const BAND_PX = { mouse: 26, touch: 40 }
const CORNER_PX = { mouse: 48, touch: 56 }

interface Handlers {
  /** Whole steps, or quarter steps when `fine`. */
  step?: (edge: Edge, steps: number, fine: boolean) => void
  /** Once per slide, for edges that `swipes` says yes to. */
  swipe?: (edge: Edge, direction: number) => void
  begin?: (edge: Edge) => void
  end?: (edge: Edge) => void
  tap?: (corner: Corner) => void
  /** `typed` when it was Enter or Space on the corner. */
  doubleTap?: (corner: Corner, typed?: boolean) => void
  /** Pressed in a corner and kept there. */
  hold?: (corner: Corner) => void
  /** The finger, 0..1 from the top left. */
  point?: (u: number, v: number, down?: boolean) => void
  leave?: () => void
}
interface Options {
  edges?: Edge[]
  corners?: Corner[]
  swipes?: (edge: Edge) => boolean
  /** How many steps a full slide covers, when it isn't 16. */
  count?: (edge: Edge) => number
  band?: number
  on: Handlers
}

export function wirePad(el: HTMLElement, signal: AbortSignal, { edges = EDGES, corners = [], swipes = () => false, count = () => 16, band = 8.5, on }: Options) {
  const recognizer = new EdgeRecognizer({ edges, corners, holds: on.hold ? corners : [] })
  let mapper: StepMapper | null = null
  let fine = false
  let swiped = false
  let pressed: number | null = null
  let box: DOMRect | null = null
  let resting = 0

  const measure = (type: string) => {
    box = el.getBoundingClientRect()
    const mm = SURFACE.w / box.width
    const kind = type === 'touch' ? 'touch' : 'mouse'
    recognizer.band = Math.max(band, BAND_PX[kind] * mm)
    recognizer.corner = Math.max(12, CORNER_PX[kind] * mm)
    return box
  }
  const at = (event: PointerEvent) => {
    const { left, top, width, height } = box ?? measure(event.pointerType)
    const u = Math.min(Math.max((event.clientX - left) / width, 0), 1)
    const v = Math.min(Math.max((event.clientY - top) / height, 0), 1)
    return { u, v, x: u * SURFACE.w, y: (1 - v) * SURFACE.h }
  }

  const handle = (gesture: Gesture | null) => {
    if (gesture?.type === 'slide-began') {
      mapper = null
      swiped = false
      on.begin?.(gesture.edge)
    } else if (gesture?.type === 'slide-moved' && swipes(gesture.edge)) {
      if (swiped || Math.abs(gesture.travel) < SWIPE_DISTANCE) return
      swiped = true
      on.swipe?.(gesture.edge, Math.sign(gesture.travel))
    } else if (gesture?.type === 'slide-moved') {
      mapper ??= new StepMapper(gesture.edge, count(gesture.edge) * (fine ? 4 : 1))
      const steps = mapper.steps(gesture.travel)
      if (steps) on.step?.(gesture.edge, steps, fine)
    } else if (gesture?.type === 'slide-ended') {
      on.end?.(gesture.edge)
    } else if (gesture?.type === 'tap') {
      on.tap?.(gesture.corner)
    } else if (gesture?.type === 'double-tap') {
      on.doubleTap?.(gesture.corner)
    } else if (gesture?.type === 'held') {
      on.hold?.(gesture.corner)
    }
  }
  const feed = (event: PointerEvent, point: Point | null) => {
    if (recognizer.phase !== 'sliding') fine = event.shiftKey && event.altKey
    handle(recognizer.frame(event.timeStamp, point))
  }
  const cancel = () => handle(recognizer.cancel())

  const glide = (event: PointerEvent) => {
    const point = at(event)
    on.point?.(point.u, point.v)
    if (recognizer.phase === 'sliding') {
      // Leaving the edge is this pointer's way of lifting off.
      if (Math.min(point.x, SURFACE.w - point.x, point.y, SURFACE.h - point.y) > recognizer.band * 2.2) cancel()
    } else if (recognizer.phase === 'ignoring' || !recognizer.edgesAt(point).length) {
      cancel()
    }
    if (recognizer.phase !== 'idle' || recognizer.edgesAt(point).length) feed(event, point)
  }

  // The page can move under a pointer that stays put.
  for (const moved of ['scroll', 'resize']) addEventListener(moved, () => (box = null), { passive: true, signal })
  el.addEventListener('pointerenter', (event) => measure(event.pointerType), { signal })
  el.addEventListener(
    'pointerdown',
    (event) => {
      if (pressed !== null || event.button > 0) return
      measure(event.pointerType)
      cancel()
      pressed = event.pointerId
      const point = at(event)
      on.point?.(point.u, point.v, true)
      feed(event, point)
      // A trackpad keeps sending frames while a finger rests; a pointer that stays put sends nothing.
      clearTimeout(resting)
      if (on.hold) resting = window.setTimeout(() => handle(recognizer.frame(event.timeStamp + HOLD_TIME, point)), HOLD_TIME)
    },
    { signal },
  )
  el.addEventListener(
    'pointermove',
    (event) => {
      if (event.pointerType !== 'touch' && pressed === null) {
        glide(event)
      } else if (event.pointerId === pressed) {
        const point = at(event)
        on.point?.(point.u, point.v, true)
        feed(event, point)
      }
    },
    { signal },
  )
  const release = (event: PointerEvent) => {
    if (event.pointerId !== pressed) return
    pressed = null
    clearTimeout(resting)
    feed(event, null)
    if (event.pointerType === 'touch') on.leave?.()
  }
  addEventListener('pointerup', release, { signal })
  addEventListener('pointercancel', release, { signal })
  el.addEventListener(
    'pointerleave',
    () => {
      if (pressed !== null) return
      cancel()
      on.leave?.()
    },
    { signal },
  )

  const keys: Record<string, number> = { ArrowUp: 1, ArrowRight: 1, ArrowDown: -1, ArrowLeft: -1, PageUp: 4, PageDown: -4, Home: -99, End: 99 }
  for (const slider of el.querySelectorAll<HTMLElement>('[role=slider][data-edge]')) {
    const edge = slider.dataset.edge as Edge
    slider.addEventListener(
      'keydown',
      (event) => {
        const by = keys[event.key]
        if (!by) return
        event.preventDefault()
        on.begin?.(edge)
        if (swipes(edge)) on.swipe?.(edge, Math.sign(by))
        else on.step?.(edge, by, event.shiftKey && event.altKey)
        on.end?.(edge)
      },
      { signal },
    )
  }
  for (const button of el.querySelectorAll<HTMLElement>('button[data-corner]')) {
    // Pointers double-tap for real; a click with no pointer behind it is Enter or Space.
    button.addEventListener('click', (event) => event.detail === 0 && on.doubleTap?.(button.dataset.corner as Corner, true), { signal })
  }
}
