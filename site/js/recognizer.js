// The app's gesture rules, carried over from Sources/BezelCore so the trackpads on
// this page behave like the real one: EdgeRecognizer.swift and StepMapper.swift.
// Distances are millimetres on the glass, times are milliseconds, y grows upwards.

const CLAIM = 2.5; // movement along the edge before a slide counts
const RATIO = 2; // at least this many times further along the edge than across it
const TAP_TIME = 180;
const TAP_MOVE = 1.5;
const DOUBLE_TAP_GAP = 300;
const DOUBLE_TAP_DISTANCE = 6;
const FULL_SCALE = 0.55; // share of an edge that covers all 16 steps
const DEAD_BAND = 0.35; // in steps

export const SURFACE = { w: 142.7, h: 85.1 };
export const SWIPE_DISTANCE = 8;

const VERTICAL = { left: true, right: true };
const EDGES = ["left", "right", "top", "bottom"];

export class EdgeRecognizer {
  phase = "idle";
  #arm = null;
  #slide = null;
  #lastTap = null;

  constructor({ band = 6, corner = 12, edges = EDGES, corners = [] } = {}) {
    Object.assign(this, { band, corner, edges, corners });
  }

  edgesAt({ x, y }) {
    const inBand = {
      left: x <= this.band,
      right: x >= SURFACE.w - this.band,
      bottom: y <= this.band,
      top: y >= SURFACE.h - this.band,
    };
    return this.edges.filter((edge) => inBand[edge]);
  }

  cornerAt({ x, y }) {
    const side = x <= this.corner ? "left" : x >= SURFACE.w - this.corner ? "right" : null;
    const end = y <= this.corner ? "bottom" : y >= SURFACE.h - this.corner ? "top" : null;
    const found = side && end ? `${end}-${side}` : null;
    return this.corners.includes(found) ? found : null;
  }

  /** One frame. `point` is null when no finger is down. Returns an event or null. */
  frame(time, point) {
    if (this.phase === "idle") return point ? this.#land(time, point) : null;
    if (this.phase === "ignoring") {
      if (!point) this.phase = "idle";
      return null;
    }
    return this.phase === "armed" ? this.#armed(time, point) : this.#sliding(point);
  }

  /** Ends whatever is in progress, without it counting as a tap. */
  cancel() {
    const slide = this.phase === "sliding" ? this.#slide : null;
    this.phase = "idle";
    return slide && { type: "slide-ended", edge: slide.edge };
  }

  #land(time, point) {
    const edges = this.edgesAt(point);
    const corner = this.cornerAt(point);
    if (!edges.length && !corner) {
      this.phase = "ignoring";
      return null;
    }
    this.#arm = { start: point, time, edges, corner, maxMove: 0 };
    this.phase = "armed";
    return { type: "armed", edges, corner };
  }

  #armed(time, point) {
    const arm = this.#arm;
    if (!point) {
      this.phase = "idle";
      return this.#lift(arm, time);
    }
    const dx = point.x - arm.start.x;
    const dy = point.y - arm.start.y;
    arm.maxMove = Math.max(arm.maxMove, Math.hypot(dx, dy));
    for (const edge of arm.edges) {
      const [along, across] = VERTICAL[edge] ? [Math.abs(dy), Math.abs(dx)] : [Math.abs(dx), Math.abs(dy)];
      if (along >= CLAIM && along >= across * RATIO) {
        this.#slide = { edge, origin: point };
        this.phase = "sliding";
        return { type: "slide-began", edge };
      }
    }
    if (arm.maxMove > CLAIM * 2) {
      this.phase = "ignoring";
      return { type: "rejected" };
    }
    return null;
  }

  #sliding(point) {
    const { edge, origin } = this.#slide;
    if (!point) {
      this.phase = "idle";
      return { type: "slide-ended", edge };
    }
    return { type: "slide-moved", edge, travel: VERTICAL[edge] ? point.y - origin.y : point.x - origin.x };
  }

  #lift(arm, time) {
    if (time - arm.time > TAP_TIME || arm.maxMove > TAP_MOVE || !arm.corner) return { type: "rejected" };
    const last = this.#lastTap;
    const again = last && last.corner === arm.corner
      && time - last.time <= DOUBLE_TAP_GAP + TAP_TIME
      && Math.hypot(arm.start.x - last.start.x, arm.start.y - last.start.y) <= DOUBLE_TAP_DISTANCE;
    this.#lastTap = again ? null : { corner: arm.corner, time, start: arm.start };
    return { type: again ? "double-tap" : "tap", corner: arm.corner };
  }
}

/** Travel to whole steps, with a dead band so a resting finger never flips a level. */
export class StepMapper {
  #index = 0;

  constructor(edge, count = 16) {
    this.stepTravel = ((VERTICAL[edge] ? SURFACE.h : SURFACE.w) * FULL_SCALE) / count;
  }

  /** Signed steps crossed since the last call, for `travel` mm since the slide began. */
  steps(travel) {
    const position = travel / this.stepTravel;
    const threshold = 0.5 + DEAD_BAND / 2;
    const before = this.#index;
    while (position >= this.#index + threshold) this.#index += 1;
    while (position <= this.#index - threshold) this.#index -= 1;
    return this.#index - before;
  }
}
