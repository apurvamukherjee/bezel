// The first screen. One state, three things that show it: the page behind, the
// laptop, and the trackpad that drives both.
import { $, $$, clamp, moveFinger, reduced, ripple, use, whenSeen } from "./dom.js";
import { wirePad } from "./pad.js";
import { sound } from "./sound.js";

const TRACKS = [
  { name: "Right Edge", colour: "#ea4a1a", glow: "#ff8a5c" },
  { name: "Sixteen Steps", colour: "#108a63", glow: "#7be0b8" },
  { name: "Round Corner", colour: "#2338ad", glow: "#8fa0ff" },
];
const SCENE_OF = { right: "volume", left: "brightness", top: "keys", bottom: "tracks" };
const LEVELS = {
  volume: { edge: "right", key: "v", glyph: "speaker", says: "slide the right edge" },
  brightness: { edge: "left", key: "b", glyph: "sun", says: "slide the left edge" },
  keys: { edge: "top", key: "k", glyph: "keys", says: "slide the top edge" },
};
const EDGE_DOES = { right: "volume", left: "brightness", top: "the keyboard light", bottom: "the next track" };
// Where each scene's colour comes in from: the edge or corner you touched.
const FROM = {
  volume: [1, 0], brightness: [-1, 0], keys: [0, -1], tracks: [0, 1],
  mission: [-1, -1], mute: [1, -1], idle: [0, 1],
};
const MENU_APP = { idle: "Finder", mission: "Finder", volume: "Music", tracks: "Music", mute: "Music", brightness: "Photos", keys: "Notes" };
// The render's own corners for the display and the trackpad, in its 860 x 800 frame.
const SCREEN = [[165.27, 26.54], [836.57, 48.08], [813.26, 492.91], [151.63, 457.31]];
const DECK = [[276.42, 627.66], [588.77, 647.03], [566.56, 742.34], [234.72, 720.19]];

export function stage() {
  const root = $(".stage");
  const pad = $("#pad");
  const laptop = $(".laptop");
  const state = { scene: "idle", v: 9, b: 12, k: 6, track: 0, muted: false };
  const floods = Object.fromEntries($$(".flood", root).map((el) => [el.classList[1], el]));
  const finger = $(".finger", pad);
  const deckFinger = $(".deck .finger");
  const caption = $(".caption", pad);
  const hud = $(".laptop .hud");
  const pointer = $(".pointer");
  let layer = 1;
  let hudTimer = 0;

  $(".screen").style.transform = quadMatrix(756, 491, SCREEN);
  $(".deck").style.transform = quadMatrix(650, 400, DECK);
  const fit = () => laptop.style.setProperty("--s", laptop.clientWidth / 860);
  new ResizeObserver(fit).observe(laptop);
  fit();

  // ---------------------------------------------------------------- scenes
  function show(scene) {
    if (scene === state.scene) return;
    const [x, y] = FROM[scene === "idle" ? state.scene : scene];
    const flood = floods[scene];
    state.scene = scene;
    root.dataset.scene = scene;
    root.classList.toggle("dark", scene === "brightness" && state.b < 6);
    document.querySelector("meta[name=theme-color]").content = {
      idle: "#dcdde1", volume: "#ff4b14", brightness: "#f7a600", keys: "#0c1a6b", tracks: "#0b7a5a",
    }[scene] ?? "#0a0a0b";
    $(".bar").style.setProperty("--fg", getComputedStyle(root).getPropertyValue("--fg"));
    $(".menubar b").textContent = MENU_APP[scene];
    if (scene !== "mission") $(".desktop").classList.remove("spread");
    flood.style.zIndex = ++layer;
    flood.classList.add("on");
    const settle = () => {
      if (state.scene !== scene) return;
      for (const other of Object.values(floods)) other.classList.toggle("on", other === flood);
    };
    if (reduced()) return settle();
    // The window slides in and its content slides the other way, so the picture stands
    // still while its colour comes in from the edge. Only transforms move.
    const timing = { duration: 620, easing: "cubic-bezier(.16, 1, .3, 1)" };
    const shift = (sign) => [{ transform: `translate(${sign * x * 100}%, ${sign * y * 100}%)` }, { transform: "none" }];
    flood.getAnimations().forEach((animation) => animation.cancel());
    flood.firstElementChild.getAnimations().forEach((animation) => animation.cancel());
    flood.animate(shift(1), timing).onfinish = settle;
    flood.firstElementChild.animate(shift(-1), timing);
  }

  const say = (title, detail) => {
    caption.firstElementChild.textContent = title;
    caption.lastElementChild.textContent = detail;
  };

  function flashHud(glyph, level) {
    use($("svg", hud), glyph);
    hud.style.setProperty("--level", level);
    hud.classList.add("on");
    clearTimeout(hudTimer);
    hudTimer = setTimeout(() => hud.classList.remove("on"), 1300);
  }

  function setLevel(scene, value) {
    const { key, glyph, says } = LEVELS[scene];
    state[key] = clamp(value, 0, 16);
    root.style.setProperty(`--${key}`, state[key]);
    if (scene === "volume") state.muted = false;
    show(scene);
    root.classList.toggle("dark", scene === "brightness" && state.b < 6);
    $(".bar").style.setProperty("--fg", getComputedStyle(root).getPropertyValue("--fg"));
    const step = Number.isInteger(state[key]) ? state[key] : state[key].toFixed(2);
    say(says, `${step} of 16`);
    flashHud(glyph, state[key] / 16);
    const slider = $(`.edge.${LEVELS[scene].edge}`, pad);
    slider.setAttribute("aria-valuenow", Math.round(state[key]));
    slider.setAttribute("aria-valuetext", `${step} of 16`);
    sound.level(state.muted ? 0 : state.v / 16);
  }

  // ---------------------------------------------------------------- tracks
  const sleeves = $$(".sleeves svg", root);
  function placeSleeves() {
    sleeves.forEach((sleeve, index) => {
      sleeve.setAttribute("class", ["here", "right", "left"][(index - state.track + 3) % 3]);
    });
  }
  function setTrack(direction) {
    state.track = (state.track + direction + 3) % 3;
    const { name, colour, glow } = TRACKS[state.track];
    root.style.setProperty("--sleeve", colour);
    root.style.setProperty("--sleeve-glow", glow);
    use($(".player .cover"), `cover-${state.track}`);
    $(".player strong").textContent = name;
    placeSleeves();
    floods.tracks.classList.toggle("back", direction < 0);
    show("tracks");
    say(direction > 0 ? "swipe the bottom edge" : "swiped back", name);
    const rails = $$(".rail", $(".edge.bottom", pad)).concat($(".deck .bottom"));
    for (const rail of rails) rail.classList.toggle("back", direction < 0);
    root.style.setProperty("--t", 16);
    setTimeout(() => root.style.setProperty("--t", 0), 420);
    const slider = $(".edge.bottom", pad);
    slider.setAttribute("aria-valuenow", state.track + 1);
    slider.setAttribute("aria-valuetext", name);
    sound.track(state.track);
  }
  placeSleeves();

  // ---------------------------------------------------------------- corners
  function corner(which) {
    ripple(pad, which);
    if (which === "top-left") {
      const open = state.scene === "mission" && $(".desktop").classList.contains("spread");
      show(open ? "idle" : "mission");
      say(open ? "slide along an edge" : "double-tapped", open ? "or double-tap a top corner" : "Mission Control");
      requestAnimationFrame(() => {
        for (const el of [$(".desktop"), floods.mission]) el.classList.toggle("spread", !open);
      });
    } else {
      state.muted = !state.muted;
      show(state.muted ? "mute" : "volume");
      say("double-tapped", state.muted ? "muted" : "sound back on");
      flashHud(state.muted ? "speaker-off" : "speaker", state.muted ? 0 : state.v / 16);
      sound.level(state.muted ? 0 : state.v / 16);
    }
  }

  // ---------------------------------------------------------------- the trackpad
  let owned = false;
  const own = () => {
    if (owned) return;
    owned = true;
    demo.stop();
    finger.classList.remove("on");
    deckFinger.classList.remove("on");
  };
  const point = (u, v, down) => {
    moveFinger(finger, u, v, down);
    moveFinger(deckFinger, u, v, down);
  };
  let sliding = false;

  wirePad(pad, {
    corners: ["top-left", "top-right"],
    swipes: ["bottom"],
    on: {
      begin: (edge) => {
        own();
        sliding = true;
        if (edge !== "bottom") setLevel(SCENE_OF[edge], state[LEVELS[SCENE_OF[edge]].key]);
      },
      step: (edge, steps, fine) => {
        const scene = SCENE_OF[edge];
        const before = state[LEVELS[scene].key];
        setLevel(scene, before + steps * (fine ? 0.25 : 1));
        if (state[LEVELS[scene].key] !== before) {
          sound.tick();
          navigator.vibrate?.(5);
        }
      },
      swipe: (_edge, direction) => {
        own();
        setTrack(direction);
        sound.tick();
        navigator.vibrate?.(9);
      },
      end: () => (sliding = false),
      tap: (which) => {
        own();
        ripple(pad, which);
        say("once more", which === "top-left" ? "double-tap for Mission Control" : "double-tap to mute");
      },
      doubleTap: (which) => {
        own();
        corner(which);
        sound.tick();
      },
      point: (u, v, down) => {
        own();
        point(u, v, down);
        // Away from the edges the pad is still a trackpad. While an edge slides, the pointer stays put.
        if (!sliding && u > 0.14 && u < 0.86 && v > 0.2 && v < 0.8) {
          pointer.style.opacity = 1;
          pointer.style.transform = `translate(${((u - 0.14) / 0.72) * 740}px, ${((v - 0.2) / 0.6) * 470}px)`;
        }
      },
      leave: () => {
        finger.classList.remove("on");
        deckFinger.classList.remove("on");
      },
    },
  });
  pad.addEventListener("pointerover", (event) => {
    const edge = event.target.closest(".edge")?.dataset.edge;
    if (!edge || sliding || state.scene === SCENE_OF[edge]) return;
    say(edge === "bottom" ? "swipe this edge" : "slide this edge", `for ${EDGE_DOES[edge]}`);
  });

  // ---------------------------------------------------------------- with nobody at the pad, a finger shows how
  const demo = ghost({ point, setLevel, setTrack, corner, say, state, show, sliding: (on) => finger.classList.toggle("down", on) });
  const hold = $(".hold");
  hold.hidden = reduced();
  demo.onstop = () => (hold.textContent = "play the demo");
  hold.addEventListener("click", () => {
    if (!owned) return own();
    owned = false;
    hold.textContent = "pause the demo";
    demo.start();
  });

  whenSeen(root, (seen) => {
    root.classList.toggle("live", seen);
    sound.near(seen);
    if (!reduced() && !owned) seen ? demo.start() : demo.pause();
  }, { threshold: 0.15 });

  // ---------------------------------------------------------------- sound, only when asked for
  const button = $(".sound");
  button.addEventListener("click", () => {
    const on = sound.toggle();
    button.setAttribute("aria-pressed", String(on));
    use(button, on ? "speaker" : "speaker-off");
    button.lastElementChild.textContent = on ? "sound on" : "play it with sound";
    sound.track(state.track);
    sound.level(state.muted ? 0 : state.v / 16);
  });
}

/** The finger that runs the edges until a visitor takes over. */
function ghost({ point, setLevel, setTrack, corner, say, state, show, sliding }) {
  let timer = 0;
  let frame = 0;
  const api = { start, stop, pause, onstop: null };
  const at = { right: (u) => [0.945, 0.86 - 0.72 * u], left: (u) => [0.055, 0.86 - 0.72 * u], top: (u) => [0.13 + 0.74 * u, 0.09], bottom: (u) => [0.22 + 0.56 * u, 0.91] };
  const slide = (edge, scene, key, low, high) => ({
    length: 2300,
    begin: () => setLevel(scene, low),
    draw: (x) => {
      const eased = 0.5 - 0.5 * Math.cos(Math.PI * clamp((x - 0.12) / 0.62, 0, 1));
      const level = low + (high - low) * eased;
      point(...at[edge](level / 16), true);
      if (Math.round(level) !== state[key]) setLevel(scene, Math.round(level));
    },
  });
  const swipe = {
    length: 1150,
    begin: () => {},
    draw(x) {
      point(...at.bottom(clamp(x / 0.45, 0, 1)), x < 0.5);
      if (x > 0.3 && !this.done) {
        this.done = true;
        setTrack(1);
      }
    },
  };
  const tap = (which, u, v) => ({
    length: 2300,
    begin: () => {},
    draw(x) {
      point(u, v, (x > 0.1 && x < 0.15) || (x > 0.2 && x < 0.25));
      if (x > 0.22 && !this.done) {
        this.done = true;
        corner(which);
      }
    },
  });
  const rest = (length) => ({
    length,
    still: true,
    begin: () => {
      show("idle");
      say("slide along an edge", "or double-tap a top corner");
      document.querySelectorAll(".pad .finger, .deck .finger").forEach((el) => el.classList.remove("on"));
    },
  });
  const script = () => [
    rest(1700),
    slide("right", "volume", "v", 3, 15),
    slide("left", "brightness", "b", 2, 16),
    slide("top", "keys", "k", 0, 16),
    { ...swipe }, { ...swipe },
    tap("top-left", 0.075, 0.12),
    tap("top-right", 0.925, 0.12),
  ];
  let beats = script();
  let index = 0;

  function play() {
    if (index >= beats.length) {
      beats = script();
      index = 0;
    }
    const beat = beats[index];
    beat.begin();
    const began = performance.now();
    const step = (now) => {
      const x = (now - began) / beat.length;
      if (x < 1) {
        beat.draw(x);
        frame = requestAnimationFrame(step);
      } else {
        index += 1;
        play();
      }
    };
    if (beat.still) timer = setTimeout(() => ((index += 1), play()), beat.length);
    else frame = requestAnimationFrame(step);
  }
  function pause() {
    clearTimeout(timer);
    cancelAnimationFrame(frame);
    sliding(false);
  }
  function start() {
    pause();
    play();
  }
  function stop() {
    pause();
    api.onstop?.();
  }
  return api;
}

/** The CSS matrix that lays a w x h box onto four points, clockwise from the top left. */
function quadMatrix(w, h, [a, b, c, d]) {
  const dx1 = b[0] - c[0], dx2 = d[0] - c[0], sx = a[0] - b[0] + c[0] - d[0];
  const dy1 = b[1] - c[1], dy2 = d[1] - c[1], sy = a[1] - b[1] + c[1] - d[1];
  const det = dx1 * dy2 - dx2 * dy1;
  const g = (sx * dy2 - dx2 * sy) / det, i = (dx1 * sy - sx * dy1) / det;
  const m = [
    (b[0] - a[0] + g * b[0]) / w, (b[1] - a[1] + g * b[1]) / w, 0, g / w,
    (d[0] - a[0] + i * d[0]) / h, (d[1] - a[1] + i * d[1]) / h, 0, i / h,
    0, 0, 1, 0, a[0], a[1], 0, 1,
  ];
  return `matrix3d(${m.map((n) => +n.toFixed(8)).join()})`;
}
