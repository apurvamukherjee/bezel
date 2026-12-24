// The app's gesture rules, carried over from Sources/BezelCore so the trackpads on
// this page behave like the real one: EdgeRecognizer.swift and StepMapper.swift.
// Distances are millimetres on the glass, times are milliseconds, y grows upwards.
import type { Corner, Edge } from './dom'

const CLAIM = 2.5 // movement along the edge before a slide counts
const RATIO = 2 // at least this many times further along the edge than across it
const TAP_TIME = 180
const TAP_MOVE = 1.5
const DOUBLE_TAP_GAP = 300
const DOUBLE_TAP_DISTANCE = 6
export const HOLD_TIME = 450 // resting in a corner before it counts as held
const FULL_SCALE = 0.55 // share of an edge that covers all 16 steps
const DEAD_BAND = 0.35 // in steps

export const SURFACE = { w: 142.7, h: 85.1 }
export const SWIPE_DISTANCE = 8
export const EDGES: Edge[] = ['left', 'right', 'top', 'bottom']

const vertical = (edge: Edge) => edge === 'left' || edge === 'right'

export interface Point {
  x: number
  y: number
}
export type Gesture =
  | { type: 'armed'; edges: Edge[]; corner: Corner | null }
  | { type: 'rejected' }
  | { type: 'slide-began' | 'slide-ended'; edge: Edge }
  | { type: 'slide-moved'; edge: Edge; travel: number }
  | { type: 'tap' | 'double-tap' | 'held'; corner: Corner }

interface Arm {
  start: Point
  time: number
  edges: Edge[]
  corner: Corner | null
  maxMove: number
}

export class EdgeRecognizer {
  phase: 'idle' | 'armed' | 'sliding' | 'ignoring' = 'idle'
  band = 6
  corner = 12
  edges: Edge[]
  corners: Corner[]
  holds: Corner[]
  #arm: Arm | null = null
  #slide: { edge: Edge; origin: Point } | null = null
  #lastTap: { corner: Corner; time: number; start: Point } | null = null

  constructor({ edges = EDGES, corners = [], holds = [] }: { edges?: Edge[]; corners?: Corner[]; holds?: Corner[] } = {}) {
    this.edges = edges
    this.corners = corners
    this.holds = holds
  }

  edgesAt({ x, y }: Point) {
    const inBand = {
      left: x <= this.band,
      right: x >= SURFACE.w - this.band,
      bottom: y <= this.band,
      top: y >= SURFACE.h - this.band,
    }
    return this.edges.filter((edge) => inBand[edge])
  }

  cornerAt({ x, y }: Point) {
    const side = x <= this.corner ? 'left' : x >= SURFACE.w - this.corner ? 'right' : null
    const end = y <= this.corner ? 'bottom' : y >= SURFACE.h - this.corner ? 'top' : null
    return this.corners.find((corner) => corner === `${end}-${side}`) ?? null
  }

  /** One frame. `point` is null when no finger is down. Returns an event or null. */
  frame(time: number, point: Point | null): Gesture | null {
    if (this.phase === 'idle') return point ? this.#land(time, point) : null
    if (this.phase === 'ignoring') {
      if (!point) this.phase = 'idle'
      return null
    }
    return this.phase === 'armed' ? this.#armed(this.#arm!, time, point) : this.#sliding(this.#slide!, point)
  }

  /** Ends whatever is in progress, without it counting as a tap. */
  cancel(): Gesture | null {
    const slide = this.phase === 'sliding' ? this.#slide : null
    this.phase = 'idle'
    return slide && { type: 'slide-ended', edge: slide.edge }
  }

  #land(time: number, point: Point): Gesture | null {
    const edges = this.edgesAt(point)
    const corner = this.cornerAt(point)
    if (!edges.length && !corner) {
      this.phase = 'ignoring'
      return null
    }
    this.#arm = { start: point, time, edges, corner, maxMove: 0 }
    this.phase = 'armed'
    return { type: 'armed', edges, corner }
  }

  #armed(arm: Arm, time: number, point: Point | null): Gesture | null {
    if (!point) {
      this.phase = 'idle'
      return this.#lift(arm, time)
    }
    const dx = Math.abs(point.x - arm.start.x)
    const dy = Math.abs(point.y - arm.start.y)
    arm.maxMove = Math.max(arm.maxMove, Math.hypot(dx, dy))
    for (const edge of arm.edges) {
      const [along, across] = vertical(edge) ? [dy, dx] : [dx, dy]
      if (along >= CLAIM && along >= across * RATIO) {
        this.#slide = { edge, origin: point }
        this.phase = 'sliding'
        return { type: 'slide-began', edge }
      }
    }
    if (arm.maxMove > CLAIM * 2) {
      this.phase = 'ignoring'
      return { type: 'rejected' }
    }
    if (arm.corner && this.holds.includes(arm.corner) && time - arm.time >= HOLD_TIME && arm.maxMove <= CLAIM) {
      this.phase = 'ignoring'
      return { type: 'held', corner: arm.corner }
    }
    return null
  }

  #sliding({ edge, origin }: { edge: Edge; origin: Point }, point: Point | null): Gesture {
    if (!point) {
      this.phase = 'idle'
      return { type: 'slide-ended', edge }
    }
    return { type: 'slide-moved', edge, travel: vertical(edge) ? point.y - origin.y : point.x - origin.x }
  }

  #lift({ start, time: landed, corner, maxMove }: Arm, time: number): Gesture {
    if (time - landed > TAP_TIME || maxMove > TAP_MOVE || !corner) return { type: 'rejected' }
    const last = this.#lastTap
    const again =
      last?.corner === corner &&
      time - last.time <= DOUBLE_TAP_GAP + TAP_TIME &&
      Math.hypot(start.x - last.start.x, start.y - last.start.y) <= DOUBLE_TAP_DISTANCE
    this.#lastTap = again ? null : { corner, time, start }
    return { type: again ? 'double-tap' : 'tap', corner }
  }
}

/** Travel to whole steps, with a dead band so a resting finger never flips a level. */
export class StepMapper {
  stepTravel: number
  #index = 0

  constructor(edge: Edge, count = 16) {
    this.stepTravel = ((vertical(edge) ? SURFACE.h : SURFACE.w) * FULL_SCALE) / count
  }

  /** Signed steps crossed since the last call, for `travel` mm since the slide began. */
  steps(travel: number) {
    const position = travel / this.stepTravel
    const threshold = 0.5 + DEAD_BAND / 2
    const before = this.#index
    while (position >= this.#index + threshold) this.#index += 1
    while (position <= this.#index - threshold) this.#index -= 1
    return this.#index - before
  }
}
