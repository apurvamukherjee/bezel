export const $ = (selector, root = document) => root.querySelector(selector);
export const $$ = (selector, root = document) => [...root.querySelectorAll(selector)];
export const clamp = (value, low, high) => Math.min(Math.max(value, low), high);

const calm = matchMedia("(prefers-reduced-motion: reduce)");
export const reduced = () => calm.matches;

export const use = (svg, symbol) => $("use", svg).setAttribute("href", `#${symbol}`);

/** Calls back when `el` enters or leaves the window. */
export function whenSeen(el, callback, options) {
  new IntersectionObserver((entries) => callback(entries.at(-1).isIntersecting), options).observe(el);
}

/** Moves a drawn finger inside a pad; `u`, `v` run 0..1 from the top left. */
export function moveFinger(finger, u, v, down = false) {
  const { clientWidth, clientHeight } = finger.parentElement;
  finger.style.transform = `translate(${u * clientWidth}px, ${v * clientHeight}px)`;
  finger.classList.add("on");
  finger.classList.toggle("down", down);
}

export function ripple(pad, corner) {
  const ring = document.createElement("i");
  ring.className = "ripple";
  const spot = $(`[data-corner=${corner}]`, pad);
  const [end, side] = corner.split("-");
  ring.style.left = `${side === "left" ? spot.offsetWidth * 0.3 : pad.clientWidth - spot.offsetWidth * 0.3}px`;
  ring.style.top = `${end === "top" ? spot.offsetHeight * 0.3 : pad.clientHeight - spot.offsetHeight * 0.3}px`;
  ring.addEventListener("animationend", () => ring.remove());
  setTimeout(() => ring.remove(), 900);
  pad.append(ring);
}
