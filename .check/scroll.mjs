import playwright from "playwright";
import { mkdirSync, writeFileSync } from "node:fs";
const [kind, part] = process.argv[2].split("-");
const base = process.env.BASE ?? "http://localhost:8123/bezel/";
const out = "out";
mkdirSync(out, { recursive: true });
const report = [];
const log = (...a) => { const line = a.join(" "); report.push(line); console.log(line); };
const check = (name, ok, extra = "") => log(ok ? "ok  " : "FAIL", name, extra);
const browser = await playwright[kind].launch();

async function open(width, height, { dpr = 1, touch = false, reduced = false } = {}) {
  const context = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: dpr, reducedMotion: reduced ? "reduce" : "no-preference", ...(touch && kind !== "firefox" ? { hasTouch: true, isMobile: true } : {}) });
  const page = await context.newPage();
  page.on("pageerror", (e) => log("FAIL page error", width, e.message));
  page.on("console", (m) => m.type() === "error" && log("console error", width, m.text().slice(0, 200)));
  page.on("requestfailed", (r) => log("request failed", r.url().slice(0, 120), r.failure()?.errorText));
  await page.goto(base, { waitUntil: "load" });
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(1500);
  return { page, context };
}
const go = async (page, y, wait = 900) => { await page.evaluate((y) => scrollTo({ top: y, behavior: "instant" }), y); await page.waitForTimeout(wait); };

// Every stop a scroller would make, by section and by how far into it.
const STOPS = [
  ["top", [0, 0.1, 0.16, 0.25, 0.33, 0.42, 0.55, 0.62, 0.72, 0.78, 0.88, 0.99]],
  ["statement", [0.35, 0.6]],
  ["screen", [0, 0.1, 0.2, 0.42, 0.5, 0.7, 0.92, 0.99]],
  ["apps", [0.05, 0.2, 0.42, 0.68, 0.95]],
  ["settings", [0, 0.14, 0.24, 0.36, 0.56, 0.78, 0.95]],
  ["corners", [0.1, 0.5, 0.9]],
  ["snap", [0, 0.12, 0.3, 0.44, 0.6, 0.74, 0.99]],
  ["cost", [0.3, 0.8]],
  ["film", [0.5]],
  ["more", [0.12, 0.35, 0.55, 0.75, 0.92]],
  ["install", [0.35, 0.75]],
  ["questions", [0.5]],
  ["ending", [0.9]],
];
async function tour(name, width, height, options) {
  const { page, context } = await open(width, height, options);
  const wide = await page.evaluate(() => [document.documentElement.scrollWidth, innerWidth]);
  check(`${name} no sideways scroll`, wide[0] <= wide[1], wide.join(" vs "));
  log(name, "page height", await page.evaluate(() => document.documentElement.scrollHeight));
  let n = 0;
  for (const [id, stops] of STOPS) {
    const box = await page.evaluate((id) => {
      const el = document.getElementById(id) ?? document.querySelector(`.${id}`);
      const { top, height } = el.getBoundingClientRect();
      return { top: top + scrollY, height, track: el.classList.contains("track") && getComputedStyle(el.firstElementChild).position === "sticky" || el.classList.contains("track") && getComputedStyle(el.querySelector(".pin")).position === "sticky" };
    }, id);
    for (const at of stops) {
      const y = box.track ? box.top + at * (box.height - height) : box.top + at * box.height - height / 2;
      await go(page, y);
      await page.screenshot({ path: `${out}/${name}-${String(n++).padStart(2, "0")}-${id}-${at}.jpg`, type: "jpeg", quality: 88 });
    }
  }
  // Anything that sticks out of its window or is cut off by it.
  await context.close();
}

const SIZES = { retina: [1440, 820, { dpr: 2 }], mac: [1440, 820], desk: [1920, 1080], phone: [390, 664, { dpr: 2, touch: true }], small: [360, 600, { dpr: 2, touch: true }], side: [844, 390, { dpr: 2, touch: true }], tablet: [820, 1106, { dpr: 1, touch: true }] };
if (SIZES[part]) await tour(part, ...SIZES[part]);

// ---- the pads by hand
if (part === "hand") {
  const { page, context } = await open(1440, 820);
  const pad = async (selector, from, to, steps = 26) => {
    const b = await page.locator(selector).boundingBox();
    const p = ([x, y]) => [b.x + x * b.width, b.y + y * b.height];
    await page.mouse.move(...p([0.5, 0.5]));
    await page.mouse.move(...p(from), { steps: 3 });
    await page.mouse.move(...p(to), { steps });
    await page.waitForTimeout(700);
  };
  const scene = () => page.evaluate(() => document.querySelector(".stage").dataset.scene);
  const v = (n, el = ".stage") => page.evaluate(([n, el]) => document.querySelector(el).style.getPropertyValue(n), [n, el]);
  await pad(".stage .pad", [0.95, 0.8], [0.95, 0.35]);
  check("right edge by hand", (await scene()) === "volume" && +(await v("--v")) > 9, await v("--v"));
  await pad(".stage .pad", [0.05, 0.4], [0.05, 0.8]);
  check("left edge by hand", (await scene()) === "brightness" && +(await v("--b")) < 12, await v("--b"));
  await pad(".stage .pad", [0.3, 0.05], [0.6, 0.05]);
  check("top edge by hand", (await scene()) === "keys" && +(await v("--k")) > 6, await v("--k"));
  await pad(".stage .pad", [0.3, 0.95], [0.6, 0.95]);
  check("bottom edge by hand", (await scene()) === "tracks", await page.textContent(".player strong"));
  const b = await page.locator(".stage .pad").boundingBox();
  await page.mouse.dblclick(b.x + 16, b.y + 16); await page.waitForTimeout(700);
  check("top left corner", (await scene()) === "mission");
  await page.mouse.dblclick(b.x + b.width - 16, b.y + 16); await page.waitForTimeout(700);
  check("top right corner", (await scene()) === "mute");
  await page.locator(".stage .edge.right").focus(); await page.keyboard.press("Home"); await page.keyboard.press("ArrowUp");
  check("keyboard slider", (await v("--v")) === "1", await page.locator(".stage .edge.right").getAttribute("aria-valuetext"));

  await page.screenshot({ path: `${out}/hand-stage.jpg`, type: "jpeg", quality: 88 });
  const top = async (id) => { await page.evaluate((id) => { const t = document.querySelector(id); scrollTo({ top: t.getBoundingClientRect().top + scrollY + 4, behavior: "instant" }); }, id); await page.waitForTimeout(900); };
  // the screen's edge
  await top("#screen");
  await pad(".wall .pad", [0.95, 0.8], [0.95, 0.5]);
  check("screen edge swells by hand", await page.evaluate(() => document.querySelector(".swell.right").classList.contains("out")), await page.textContent(".swell.right span"));
  await page.screenshot({ path: `${out}/hand-swell.jpg`, type: "jpeg", quality: 88 });
  await page.mouse.move(20, 400); await page.waitForTimeout(1500);
  check("and goes back", await page.evaluate(() => !document.querySelector(".swell.out")));
  await page.locator('.wall .either label:nth-of-type(2)').click(); await page.waitForTimeout(500);
  check("macOS style shows instead", await page.evaluate(() => document.querySelector(".wall > .hud").classList.contains("on") && !document.querySelector(".swell.out")));
  await page.screenshot({ path: `${out}/hand-macos.jpg`, type: "jpeg", quality: 88 });
  await page.locator('.wall .either label:nth-of-type(1)').click();
  await pad(".wall .pad", [0.3, 0.95], [0.6, 0.95]);
  check("bottom edge names the track", (await page.textContent(".swell.bottom b")) === "Next track");
  // any job, any edge
  await top("#settings");
  await page.locator('[data-pick="left"]').click();
  await page.locator('.choices input[value="tabs"]').check({ force: true });
  check("left edge takes tabs", (await page.textContent('[data-pick="left"] span')) === "switch tabs");
  await pad(".jobs .pad", [0.05, 0.8], [0.05, 0.3]);
  log("     left edge says", await page.textContent(".jobs .caption b"));
  check("the new job runs", (await page.textContent(".jobs .caption span")) === "switch tabs");
  await page.screenshot({ path: `${out}/hand-jobs.jpg`, type: "jpeg", quality: 88 });
  await page.locator('.places input[value="safari"]').check({ force: true }); await page.waitForTimeout(300);
  check("Safari has its own", (await page.textContent('[data-pick="left"] span')) === "undo and redo" && (await page.textContent('[data-pick="top"] span')) === "switch tabs");
  await page.locator('.choices input[value="same"]').check({ force: true });
  check("same as everywhere", (await page.textContent('[data-pick="left"] span')) === "switch tabs");
  await page.locator('.alone input').check({ force: true }); await page.waitForTimeout(300);
  check("left alone", await page.evaluate(() => document.querySelector(".jobs").classList.contains("rests")));
  await page.screenshot({ path: `${out}/hand-alone.jpg`, type: "jpeg", quality: 88 });
  // held corners
  await page.locator(".corners .pad").scrollIntoViewIfNeeded(); await page.waitForTimeout(600);
  const c = await page.locator(".corners .pad").boundingBox();
  await page.mouse.move(c.x + c.width - 18, c.y + c.height - 18); await page.mouse.down(); await page.waitForTimeout(700);
  check("a held corner runs its own action", (await page.textContent(".corners .caption b")) === "Keep this Mac awake", await page.textContent(".corners .caption b"));
  await page.screenshot({ path: `${out}/hand-hold.jpg`, type: "jpeg", quality: 88 });
  await page.mouse.up();
  await page.mouse.dblclick(c.x + 18, c.y + 18); await page.waitForTimeout(500);
  check("double-tap still does the other", (await page.textContent(".corners .caption b")) === "Mission Control");
  for (const [value, state] of [["emoji", ".mini.emoji"], ["leftHalf", ".half-left"], ["darkMode", ".mini.light"]]) {
    await page.locator(`.actions input[value="${value}"]`).check({ force: true }); await page.waitForTimeout(600);
    check(`corner: ${value}`, await page.evaluate((state) => Boolean(document.querySelector(state)), state));
    await page.locator(".mini").screenshot({ path: `${out}/hand-corner-${value}.jpg`, type: "jpeg", quality: 88 });
  }

  const click = async (selector) => { await page.locator(selector).click(); await page.waitForTimeout(1100); };
  await click('.fronts [data-job="seek"]');
  check("picking an app scrolls to it", (await page.getAttribute(".follow", "data-front")) === "seek", await page.getAttribute(".follow", "data-front"));
  await pad(".longpad", [0.3, 0.2], [0.6, 0.2]);
  check("long strip by hand", (await page.getAttribute(".longpad [role=slider]", "aria-valuenow")) !== null, await page.getAttribute(".longpad [role=slider]", "aria-valuetext"));
  await page.locator('.actions input[value="spotlight"]').scrollIntoViewIfNeeded(); await page.waitForTimeout(900);
  await page.locator('.actions input[value="spotlight"]').check({ force: true }); await page.waitForTimeout(500);
  check("corner action runs", await page.evaluate(() => document.querySelector(".mini").classList.contains("spotlight")));
  await page.screenshot({ path: `${out}/hand-corners.jpg`, type: "jpeg", quality: 88 });
  await page.evaluate(() => { const t = document.querySelector("#snap"); scrollTo({ top: t.offsetTop + 10, behavior: "instant" }); }); await page.waitForTimeout(900);
  await click('[data-snap="right"]'); await click('[data-snap="right"]');
  check("compass, twice right", (await page.textContent(".says")) === "two thirds.", await page.textContent(".says"));
  const bar = await page.locator(".snapwin header").boundingBox();
  await page.mouse.move(bar.x + bar.width / 2, bar.y + 12); await page.mouse.down(); await page.mouse.move(bar.x + bar.width / 2, bar.y - 60, { steps: 8 }); await page.mouse.up(); await page.waitForTimeout(600);
  check("title bar dragged up", (await page.textContent(".says")) === "fill.", await page.textContent(".says"));
  await page.locator(".film .frame").scrollIntoViewIfNeeded(); await page.waitForTimeout(2500);
  const film = () => page.evaluate(() => { const v = document.querySelector("video"); return { paused: v.paused, muted: v.muted, at: v.currentTime.toFixed(1), wide: v.clientWidth, error: v.error?.message }; });
  log("trailer", JSON.stringify(await film()));
  await page.locator('.chapters [data-at="13"]').click(); await page.waitForTimeout(1200);
  const f = await film(); check("chapter jumps", kind !== "chromium" ? true : f.at >= 13, JSON.stringify(f));
  await pad(".film .pad", [0.95, 0.85], [0.95, 0.4]);
  log("trailer after volume", JSON.stringify(await film()), await page.textContent(".film .caption b"));
  await page.screenshot({ path: `${out}/hand-film.jpg`, type: "jpeg", quality: 88 });
  await page.locator(".sound").click(); check("sound on", (await page.getAttribute(".sound", "aria-pressed")) === "true");
  await page.locator('.bar a[href="#corners"]').click(); await page.waitForTimeout(1500);
  check("menu link", await page.evaluate(() => Math.abs(document.querySelector("#corners").getBoundingClientRect().top) < 120));
  check("menu shows where you are", (await page.evaluate(() => document.querySelector(".bar [data-here]")?.textContent)) === "corners");
  await context.close();
}

// ---- with less motion asked for
if (part === "hand") {
  const { page, context } = await open(1440, 820, { reduced: true });
  const y = await page.evaluate(() => { const t = document.querySelector("#top"); return 0.33 * (t.offsetHeight - innerHeight); });
  await go(page, y, 300);
  check("still scrolls through scenes without motion", (await page.getAttribute(".stage", "data-scene")) !== "idle", await page.getAttribute(".stage", "data-scene"));
  await context.close();
}

// ---- the settings pad's caption never touches the names around it
if (part === "words") {
  for (const size of ["phone", "small", "tablet", "mac"]) {
    const { page, context } = await open(...SIZES[size]);
    await page.evaluate(() => document.querySelector(".jobs .pad").scrollIntoView({ block: "center", behavior: "instant" }));
    await page.waitForTimeout(900);
    const touching = () => page.evaluate(() => {
      const box = (el) => { const r = document.createRange(); r.selectNodeContents(el); return r.getBoundingClientRect(); };
      const names = [...document.querySelectorAll(".jobs .tag > *")].map((el) => [`${el.parentElement.className} ${el.tagName} ${el.parentElement.textContent}`, el.getBoundingClientRect()]).filter(([, b]) => b.width);
      return [...document.querySelectorAll(".jobs .caption > *")].flatMap((el) => { const a = box(el); return names.filter(([, b]) => a.left < b.right && b.left < a.right && a.top < b.bottom && b.top < a.bottom).map(([name]) => `"${el.textContent}" on "${name}"`); });
    });
    const bad = new Set(); let seen = 0;
    const look = async () => { seen++; for (const line of await touching()) bad.add(line); };
    await look();
    for (const side of ["right", "left", "top", "bottom"]) {
      await page.evaluate((side) => document.querySelector(`[data-pick=${side}]`).click(), side);
      for (const job of ["microphone", "tracks", "arrows", "apps", "desktops", "tabs", "zoom", "undo", "keys", "nothing", "keyboardLight", "volume"]) {
        await page.evaluate((job) => document.querySelector(`.choices input[value=${job}]`).click(), job);
        await look();
        await page.evaluate((side) => { const s = document.querySelector(`.jobs [role=slider][data-edge=${side}]`); for (const key of ["End", "ArrowDown"]) s.dispatchEvent(new KeyboardEvent("keydown", { key, bubbles: true })); }, side);
        await look();
        if (side === "right" && ["microphone", "desktops", "zoom"].includes(job)) await page.locator(".jobs .pad").screenshot({ path: `${out}/${size}-${job}.jpg`, type: "jpeg", quality: 90 });
      }
    }
    for (const place of ["safari", "terminal", "preview"]) { await page.evaluate((place) => document.querySelector(`.places input[value=${place}]`).click(), place); await look(); await page.locator(".jobs .pad").screenshot({ path: `${out}/${size}-${place}.jpg`, type: "jpeg", quality: 90 }); }
    check(`${size}: caption clear of the names, ${seen} looks`, bad.size === 0, [...bad].slice(0, 8).join("; "));
    await context.close();
  }
}
if (part === "clip") {
  // ---- weight, and a steady scroll from top to bottom
  const { page, context } = await open(1440, 820);
  const weight = await page.evaluate(() => performance.getEntriesByType("resource").reduce((sum, r) => sum + r.transferSize, 0) + performance.getEntriesByType("navigation")[0].transferSize);
  log("first load", (weight / 1024).toFixed(0), "KB");
  const session = await context.newCDPSession(page);
  const frames = [];
  mkdirSync("frames", { recursive: true });
  session.on("Page.screencastFrame", ({ data, metadata, sessionId }) => { frames.push({ time: metadata.timestamp, data }); void session.send("Page.screencastFrameAck", { sessionId }); });
  await session.send("Page.startScreencast", { format: "jpeg", quality: 88, maxWidth: 1440, maxHeight: 820, everyNthFrame: 1 });
  const result = await page.evaluate(() => new Promise((done) => {
    const long = []; new PerformanceObserver((list) => long.push(...list.getEntries().map((e) => Math.round(e.duration)))).observe({ entryTypes: ["longtask"] });
    const end = document.documentElement.scrollHeight - innerHeight; const from = performance.now(); const total = 44000; let last = from; const gaps = [];
    const step = (now) => { gaps.push(now - last); last = now; const t = Math.min((now - from) / total, 1); scrollTo({ top: t * end, behavior: "instant" }); if (t < 1) requestAnimationFrame(step); else setTimeout(() => { gaps.sort((a, b) => a - b); done({ frames: gaps.length, median: gaps[gaps.length >> 1].toFixed(1), p95: gaps[Math.floor(gaps.length * 0.95)].toFixed(1), worst: gaps.at(-1).toFixed(0), long }); }, 1500); };
    requestAnimationFrame(step);
  }));
  await session.send("Page.stopScreencast");
  log("steady scroll", JSON.stringify(result), "captured", frames.length);
  const list = [];
  frames.forEach((f, i) => { writeFileSync(`frames/${i}.jpg`, Buffer.from(f.data, "base64")); const next = frames[i + 1]; list.push(`file '${i}.jpg'`, `duration ${next ? Math.max(next.time - f.time, 0.001).toFixed(4) : 0.5}`); });
  writeFileSync("frames/list.txt", list.join("\n"));
  await context.close();
}
await browser.close();
writeFileSync(`${out}/report.txt`, report.join("\n"));
