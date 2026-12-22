// A trace that only moves when frames arrive, which is the whole idea of the app.
// There is no loop here: one pointer event draws one tick, and then nothing runs.
import { $ } from "./dom.js";

export function nothing() {
  const scope = $(".scope");
  const canvas = $("canvas", scope);
  const count = $("[data-frames]", scope);
  const quiet = $("[data-quiet]", scope);
  const context = canvas.getContext("2d");
  let ticks = [];
  let frames = 0;
  let last = null;
  let timer = 0;

  const draw = () => {
    const { width, height } = canvas;
    const step = width / ticks.length;
    const middle = height * 0.62;
    context.clearRect(0, 0, width, height);
    context.beginPath();
    context.moveTo(0, middle);
    ticks.forEach((tick, index) => {
      const x = index * step;
      if (!tick) return context.lineTo(x + step, middle);
      context.lineTo(x + step * 0.3, middle - tick * height * 0.52);
      context.lineTo(x + step * 0.6, middle + tick * height * 0.24);
      context.lineTo(x + step, middle);
    });
    context.lineWidth = 4 * devicePixelRatio;
    context.lineJoin = "round";
    context.strokeStyle = "#0a0a0b";
    context.stroke();
  };
  const fit = () => {
    canvas.width = canvas.clientWidth * devicePixelRatio;
    canvas.height = canvas.clientHeight * devicePixelRatio;
    const wanted = Math.round(canvas.clientWidth / 11);
    ticks = [...Array(Math.max(wanted - ticks.length, 0)).fill(0), ...ticks.slice(-wanted)];
    draw();
  };
  new ResizeObserver(fit).observe(canvas);

  scope.addEventListener("pointermove", (event) => {
    const moved = last ? Math.hypot(event.clientX - last.x, event.clientY - last.y) : 0;
    last = { x: event.clientX, y: event.clientY };
    ticks.push(Math.min(0.12 + moved / 34, 1));
    ticks.shift();
    count.textContent = ++frames;
    quiet.textContent = "one for each time you moved";
    draw();
    clearTimeout(timer);
    timer = setTimeout(() => (quiet.textContent = "and it’s quiet again"), 500);
  });
}
