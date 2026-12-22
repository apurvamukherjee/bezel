// Title-bar swipes. The directions, distances and sizes are the app's own:
// SwipeRecognizer.swift and SnapLayout.swift.
import { $, $$ } from "./dom.js";

const SECTORS = ["right", "topRight", "fill", "topLeft", "left", "bottomLeft", "restore", "bottomRight"];
const START = 10; // mm before a swipe points anywhere
const THROW = 28; // mm sideways that sends the window to the next display
const PX_PER_MM = 4.2;
const HOME = { left: 14, top: 10, width: 38, height: 34 };
const ONE = { left: 1.4, top: 2, width: 71.2, height: 59 };
const TWO = { left: 78.2, top: 18, width: 20.6, height: 43 };
const SAYS = {
  fill: ["Fills the screen.", "Up again: a centred column."],
  left: ["Left half.", "Left again: two thirds.", "And again: one third."],
  right: ["Right half.", "Right again: two thirds.", "And again: one third."],
  topLeft: ["Top left quarter."], topRight: ["Top right quarter."],
  bottomLeft: ["Bottom left quarter."], bottomRight: ["Bottom right quarter."],
  restore: ["Back where it was."], throw: ["Thrown to the next display."],
};

export function snap() {
  const win = $(".snapwin");
  const ghost = $(".ghost");
  const where = $(".where");
  const bar = $("header", win);
  let frame = HOME;
  let last = null;
  let step = 0;
  let away = false;

  const place = (el, { left, top, width, height }) =>
    Object.assign(el.style, { left: `${left}%`, top: `${top}%`, width: `${width}%`, height: `${height}%` });

  function frameFor(target, times) {
    const screen = away ? TWO : ONE;
    const { left, top, width: w, height: h } = screen;
    if (target === "restore") return HOME;
    if (target === "throw") return away ? ONE : TWO;
    if (target === "fill") return times % 2 ? { left: left + w / 6, top, width: (w * 2) / 3, height: h } : screen;
    if (target === "left" || target === "right") {
      const width = w * [1 / 2, 2 / 3, 1 / 3][times % 3];
      return { left: target === "left" ? left : left + w - width, top, width, height: h };
    }
    return {
      left: target.endsWith("Left") ? left : left + w / 2,
      top: target.startsWith("top") ? top : top + h / 2,
      width: w / 2,
      height: h / 2,
    };
  }
  const nextStep = (target) => (target === last ? step + 1 : 0);

  function go(target) {
    step = nextStep(target);
    frame = frameFor(target, step);
    if (target === "throw") away = !away;
    if (target === "restore") away = false;
    last = target;
    place(win, frame);
    where.textContent = SAYS[target][step % SAYS[target].length];
  }

  function targetFor(dx, dy) {
    const distance = Math.hypot(dx, dy) / PX_PER_MM;
    if (distance < START) return null;
    const degrees = (Math.atan2(-dy, dx) * 180) / Math.PI;
    const target = SECTORS[Math.floor(((degrees + 360 + 22.5) % 360) / 45)];
    const throws = distance >= THROW && target === (away ? "left" : "right");
    return throws ? "throw" : target;
  }

  let from = null;
  let target = null;
  bar.addEventListener("pointerdown", (event) => {
    if (event.button > 0) return;
    bar.setPointerCapture(event.pointerId);
    from = { x: event.clientX, y: event.clientY };
    target = null;
  });
  bar.addEventListener("pointermove", (event) => {
    if (!from) return;
    target = targetFor(event.clientX - from.x, event.clientY - from.y);
    ghost.style.opacity = target ? 1 : 0;
    if (target) place(ghost, frameFor(target, nextStep(target)));
  });
  const done = (commit) => () => {
    if (from && target && commit) go(target);
    from = target = null;
    ghost.style.opacity = 0;
  };
  bar.addEventListener("pointerup", done(true));
  bar.addEventListener("pointercancel", done(false));
  for (const button of $$("[data-snap]")) button.addEventListener("click", () => go(button.dataset.snap));

  place(win, HOME);
  place(ghost, HOME);
}
