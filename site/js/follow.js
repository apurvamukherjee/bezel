// The top edge, long enough to use a whole arm on, and the app in front of it.
import { $, $$, clamp, moveFinger } from "./dom.js";
import { wirePad } from "./pad.js";

const FRONTS = {
  tabs: { title: "Safari, Chrome, Arc, Firefox, Edge, Brave, Vivaldi", says: "previous and next tab", steps: 8 },
  zoom: { title: "Figma, Preview, Sketch", says: "zoom out and in", steps: 8 },
  seek: { title: "IINA", says: "back and forward", steps: 16 },
  backlight: { title: "Everywhere else", says: "keyboard light", steps: 16 },
};
const at = { tabs: 0, zoom: 4, seek: 0, backlight: 5 };

export function follow() {
  const section = $(".follow");
  const front = $(".front", section);
  const pad = $("#longpad");
  const slider = $("[role=slider]", pad);
  const finger = $(".finger", pad);
  const tabs = $$(".job.tabs li", front);
  const stills = $$(".job.seek img", front);
  let job = "tabs";

  const draw = () => {
    const level = at[job];
    const { steps, says, title } = FRONTS[job];
    const most = job === "tabs" ? tabs.length - 1 : steps;
    section.style.setProperty("--k", (level / most) * 16);
    slider.setAttribute("aria-valuemax", most);
    slider.setAttribute("aria-valuenow", level);
    slider.setAttribute("aria-label", `Top edge: ${says}`);
    $("[data-says]", pad).textContent = says;
    $(".title", front).textContent = title;
    if (job === "tabs") {
      tabs.forEach((tab, index) => tab.classList.toggle("on", index === level));
      $(".sheet b", front).textContent = tabs[level].textContent;
      slider.setAttribute("aria-valuetext", tabs[level].textContent);
    } else if (job === "zoom") {
      const zoom = 2 ** ((level - 4) / 2);
      $(".artboard", front).style.transform = `scale(${zoom})`;
      $(".zoom output", front).textContent = `${Math.round(zoom * 100)}%`;
      slider.setAttribute("aria-valuetext", `${Math.round(zoom * 100)}%`);
    } else if (job === "seek") {
      const shown = Math.min(Math.floor((level / 17) * stills.length), stills.length - 1);
      stills.forEach((still, index) => still.classList.toggle("on", index === shown));
      $(".scrub i", front).style.width = `${(level / 16) * 100}%`;
      slider.removeAttribute("aria-valuetext");
    } else {
      slider.setAttribute("aria-valuetext", `${level} of 16`);
    }
  };
  const move = (by) => {
    const most = job === "tabs" ? tabs.length - 1 : FRONTS[job].steps;
    at[job] = clamp(at[job] + by, 0, most);
    draw();
  };

  const counts = { get top() { return FRONTS[job].steps; } };
  wirePad(pad, {
    edges: ["top"],
    counts,
    // The strip stands for the top edge alone, so all of it counts as edge.
    band: 200,
    on: {
      step: (_edge, steps, fine) => move(fine ? Math.sign(steps) * Math.floor(Math.abs(steps) / 4) : steps),
      point: (u, v, down) => moveFinger(finger, u, v, down),
      leave: () => finger.classList.remove("on"),
    },
  });
  for (const input of $$("input[name=front]", section)) {
    input.addEventListener("change", () => {
      job = input.value;
      front.dataset.front = job;
      draw();
    });
  }
  draw();
}
