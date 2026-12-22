// Turns a drawn trackpad into a working one. A mouse or a real trackpad only has to
// glide along an edge, with no button held, because that is how the app feels. Touch
// works as it would on glass, and every edge is also a slider for the keyboard.
import { EdgeRecognizer, SURFACE, StepMapper, SWIPE_DISTANCE } from "./recognizer.js";

const EDGES = ["left", "right", "top", "bottom"];
// A pointer on a page is coarser than a finger on glass, so the bands are a little wider
// than the app's 6 mm, and never thinner than this many pixels.
const BAND_PX = { mouse: 26, touch: 40 };
const CORNER_PX = { mouse: 48, touch: 56 };

/**
 * on.step(edge, steps, fine)   whole steps, quarter steps when `fine`
 * on.swipe(edge, direction)    once per slide, for edges named in `swipes`
 * on.begin(edge) on.end(edge) on.tap(corner) on.doubleTap(corner)
 * on.point(x, y) on.leave()    the finger, 0..1 from the top left
 */
export function wirePad(el, { edges = EDGES, corners = [], swipes = [], counts = {}, band = 8.5, on }) {
  const recognizer = new EdgeRecognizer({ edges, corners });
  let mapper = null;
  let fine = false;
  let swiped = false;
  let pressed = null;
  let box = null;

  const measure = (type) => {
    box = el.getBoundingClientRect();
    const mm = SURFACE.w / box.width;
    const kind = type === "touch" ? "touch" : "mouse";
    recognizer.band = Math.max(band, BAND_PX[kind] * mm);
    recognizer.corner = Math.max(12, CORNER_PX[kind] * mm);
  };
  const at = (event) => {
    const u = Math.min(Math.max((event.clientX - box.left) / box.width, 0), 1);
    const v = Math.min(Math.max((event.clientY - box.top) / box.height, 0), 1);
    return { u, v, x: u * SURFACE.w, y: (1 - v) * SURFACE.h };
  };

  const handle = (gesture) => {
    if (!gesture) return;
    const { type, edge } = gesture;
    if (type === "slide-began") {
      mapper = null;
      swiped = false;
      on.begin?.(edge);
    } else if (type === "slide-moved" && swipes.includes(edge)) {
      if (swiped || Math.abs(gesture.travel) < SWIPE_DISTANCE) return;
      swiped = true;
      on.swipe(edge, Math.sign(gesture.travel));
    } else if (type === "slide-moved") {
      mapper ??= new StepMapper(edge, (counts[edge] ?? 16) * (fine ? 4 : 1));
      const steps = mapper.steps(gesture.travel);
      if (steps) on.step(edge, steps, fine);
    } else if (type === "slide-ended") {
      on.end?.(edge);
    } else if (type === "tap") {
      on.tap?.(gesture.corner);
    } else if (type === "double-tap") {
      on.doubleTap?.(gesture.corner);
    }
  };
  const feed = (event, point) => {
    if (recognizer.phase !== "sliding") fine = event.shiftKey && event.altKey;
    handle(recognizer.frame(event.timeStamp, point));
  };
  const lift = (event) => feed(event, null);
  const cancel = () => handle(recognizer.cancel());

  const glide = (event) => {
    const point = at(event);
    on.point?.(point.u, point.v);
    if (recognizer.phase === "sliding") {
      // Leaving the edge is this pointer's way of lifting off.
      const { left, right, top, bottom } = distances(point);
      if (Math.min(left, right, top, bottom) > recognizer.band * 2.2) cancel();
    } else if (recognizer.phase === "ignoring" || !recognizer.edgesAt(point).length) {
      cancel();
    }
    if (recognizer.phase !== "idle" || recognizer.edgesAt(point).length) feed(event, point);
  };

  // The page can move under a pointer that stays put.
  for (const moved of ["scroll", "resize"]) addEventListener(moved, () => (box = null), { passive: true });
  el.addEventListener("pointerenter", (event) => measure(event.pointerType));
  el.addEventListener("pointerdown", (event) => {
    if (pressed !== null || event.button > 0) return;
    measure(event.pointerType);
    cancel();
    pressed = event.pointerId;
    const point = at(event);
    on.point?.(point.u, point.v, true);
    feed(event, point);
  });
  el.addEventListener("pointermove", (event) => {
    if (!box) measure(event.pointerType);
    if (event.pointerType !== "touch" && pressed === null) {
      glide(event);
    } else if (event.pointerId === pressed) {
      const point = at(event);
      on.point?.(point.u, point.v, true);
      feed(event, point);
    }
  });
  const release = (event) => {
    if (event.pointerId !== pressed) return;
    pressed = null;
    lift(event);
    if (event.pointerType === "touch") on.leave?.();
  };
  addEventListener("pointerup", release);
  addEventListener("pointercancel", release);
  el.addEventListener("pointerleave", (event) => {
    if (pressed !== null) return;
    cancel();
    on.leave?.();
  });

  for (const slider of el.querySelectorAll("[role=slider][data-edge]")) {
    const edge = slider.dataset.edge;
    slider.addEventListener("keydown", (event) => {
      const by = { ArrowUp: 1, ArrowRight: 1, ArrowDown: -1, ArrowLeft: -1, PageUp: 4, PageDown: -4, Home: -99, End: 99 }[event.key];
      if (!by) return;
      event.preventDefault();
      on.begin?.(edge);
      if (swipes.includes(edge)) on.swipe(edge, Math.sign(by));
      else on.step(edge, by, event.shiftKey && event.altKey);
    });
  }
  for (const button of el.querySelectorAll("button[data-corner]")) {
    // Pointers double-tap for real; a click with no pointer behind it is Enter or Space.
    button.addEventListener("click", (event) => event.detail === 0 && on.doubleTap?.(button.dataset.corner));
  }
}

function distances({ x, y }) {
  return { left: x, right: SURFACE.w - x, bottom: y, top: SURFACE.h - y };
}
