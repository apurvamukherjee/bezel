// Every action a corner can have, on a small desktop that does them.
import { $, $$, moveFinger, ripple, use } from "./dom.js";
import { wirePad } from "./pad.js";

const OUTPUTS = ["Headphones", "Speakers", "Living Room"];
const SONGS = ["Right Edge", "Sixteen Steps", "Round Corner"];

export function corners() {
  const mini = $(".mini");
  const pad = $("#cornerpad");
  const hud = $(".hud", mini);
  const finger = $(".finger", pad);
  const actions = Object.fromEntries($$(".actions input").map((input) => [input.value, input]));
  const chosen = { "top-left": "missionControl", "top-right": "mute" };
  let current = "top-left";
  let output = 0;
  let song = 0;
  const held = { mute: false, muteMic: false, playPause: true };
  let timer = 0;

  const name = (action) => (action ? actions[action].nextElementSibling.textContent : "Nothing");

  function choose(corner) {
    current = corner;
    for (const button of $$("[data-corner]", pad)) button.setAttribute("aria-pressed", String(button.dataset.corner === corner));
    for (const input of Object.values(actions)) input.checked = chosen[corner] === input.value;
  }
  for (const input of Object.values(actions)) {
    input.addEventListener("change", () => {
      chosen[current] = input.value;
      $(`[data-corner=${current}] span`, pad).textContent = name(input.value);
    });
  }

  function flash(glyph, { level, text } = {}) {
    use($("svg", hud), glyph);
    hud.classList.toggle("named", Boolean(text));
    $("span", hud).textContent = text ?? "";
    if (level !== undefined) hud.style.setProperty("--level", level);
    hud.classList.add("on");
    clearTimeout(timer);
    timer = setTimeout(() => hud.classList.remove("on"), 1500);
  }
  const windows = $(".windows", mini);
  /** States that a second double-tap takes back. */
  const toggle = (el, state, others = []) => {
    const on = !el.classList.contains(state);
    for (const other of others) el.classList.remove(other);
    el.classList.toggle(state, on);
  };
  const spreads = ["spread", "apart", "away"];
  const covers = ["spotlight", "screenshot", "lockScreen", "sleepDisplay"];
  const cover = (state) => toggle(mini, state, covers);
  const spread = (state) => toggle(windows, state, spreads);
  const open = (title, line) => {
    windows.classList.remove(...spreads);
    $(".page strong", mini).textContent = title;
    $(".page small", mini).textContent = line;
    mini.classList.remove("opened");
    requestAnimationFrame(() => mini.classList.add("opened"));
  };
  const perform = {
    missionControl: () => spread("spread"),
    appWindows: () => spread("apart"),
    showDesktop: () => spread("away"),
    mute: () => {
      held.mute = !held.mute;
      flash(held.mute ? "speaker-off" : "speaker", { level: held.mute ? 0 : 0.6 });
    },
    muteMic: () => {
      held.muteMic = !held.muteMic;
      flash("mic-off", { text: held.muteMic ? "Microphone off" : "Microphone on" });
    },
    switchOutput: () => flash("speaker", { text: OUTPUTS[(output = (output + 1) % OUTPUTS.length)] }),
    playPause: () => {
      held.playPause = !held.playPause;
      $(".tune small", mini).textContent = held.playPause ? "playing" : "paused";
    },
    nextTrack: () => {
      song = (song + 1) % SONGS.length;
      $(".tune strong", mini).textContent = SONGS[song];
      use($(".tune > svg", mini), `cover-${song}`);
    },
    spotlight: () => cover("spotlight"),
    screenshot: () => cover("screenshot"),
    lockScreen: () => cover("lockScreen"),
    sleepDisplay: () => cover("sleepDisplay"),
    shortcut: () => flash("sun", { text: "Shortcut ran" }),
    openApp: () => open("Notes", "opened from a corner"),
    openLink: () => open("example.com", "opened from a corner"),
  };

  wirePad(pad, {
    edges: [],
    corners: ["top-left", "top-right", "bottom-left", "bottom-right"],
    on: {
      tap: (corner) => {
        choose(corner);
        ripple(pad, corner);
      },
      doubleTap: (corner) => {
        choose(corner);
        ripple(pad, corner);
        const action = chosen[corner];
        // A dark or locked screen comes back whatever the corner does.
        if (mini.classList.contains("sleepDisplay") || mini.classList.contains("lockScreen")) mini.classList.remove(...covers);
        else if (action) perform[action]();
        $(".caption b", pad).textContent = action ? name(action) : "pick an action";
      },
      point: (u, v, down) => moveFinger(finger, u, v, down),
      leave: () => finger.classList.remove("on"),
    },
  });
}
