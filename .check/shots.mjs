import playwright from "playwright";
import { mkdirSync, writeFileSync } from "node:fs";
const kind = process.argv[2];
const base = "http://localhost:8123/bezel/";
const out = `out/${kind}`;
mkdirSync(out, { recursive: true });
const browser = await playwright[kind].launch();
const report = [];
const log = (...a) => { const line = a.join(" "); report.push(line); console.log(line); };
const check = (name, ok, extra = "") => log(ok ? "ok  " : "FAIL", name, extra);

async function open(width, height, opts = {}) {
  const context = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: opts.dpr ?? 1, reducedMotion: opts.reduced ? "reduce" : "no-preference", ...(opts.touch && kind !== "firefox" ? { hasTouch: true, isMobile: true } : {}), ...(opts.video ? { recordVideo: { dir: out, size: { width, height } } } : {}) });
  const page = await context.newPage();
  page.on("pageerror", (e) => log("FAIL page error", `${width}`, e.message));
  page.on("console", (m) => m.type() === "error" && log("console error", `${width}`, m.text().slice(0, 200)));
  page.on("requestfailed", (r) => log("request failed", r.url(), r.failure()?.errorText));
  await page.goto(base, { waitUntil: "load" });
  await page.evaluate(() => document.fonts.ready);
  return { page, context };
}
const v = (page, name) => page.evaluate((n) => document.querySelector(".stage").style.getPropertyValue(n), name);
const scene = (page) => page.evaluate(() => document.querySelector(".stage").dataset.scene);
async function glide(page, from, to, steps = 24, id = "#pad") {
  const b = await page.locator(id).boundingBox();
  const p = ([x, y]) => [b.x + x * b.width, b.y + y * b.height];
  await page.mouse.move(...p([0.5, 0.5]));
  await page.mouse.move(...p(from), { steps: 3 });
  await page.mouse.move(...p(to), { steps });
}
const shot = (page, name) => page.screenshot({ path: `${out}/${name}.jpg`, type: "jpeg", quality: 82 });

// ---- laptop sizes, every scene
const sizes = kind === "chromium" ? [[1440, 900], [1280, 660], [1920, 1080]] : [[1440, 900]];
for (const [w, h] of sizes) {
  const { page, context } = await open(w, h);
  await page.waitForTimeout(500);
  await shot(page, `${w}-0-idle`);
  await glide(page, [0.95, 0.8], [0.95, 0.35]); await page.waitForTimeout(900);
  check(`${w} right edge`, (await scene(page)) === "volume" && +(await v(page, "--v")) > 9, `v=${await v(page, "--v")}`);
  await shot(page, `${w}-1-volume`);
  await glide(page, [0.05, 0.8], [0.05, 0.62]); await page.waitForTimeout(900);
  check(`${w} left edge`, (await scene(page)) === "brightness", `b=${await v(page, "--b")}`);
  await shot(page, `${w}-2-brightness`);
  await glide(page, [0.05, 0.3], [0.05, 0.85]); await page.waitForTimeout(700);
  await shot(page, `${w}-2-brightness-low`);
  await glide(page, [0.3, 0.06], [0.45, 0.06]); await page.waitForTimeout(900);
  check(`${w} top edge`, (await scene(page)) === "keys", `k=${await v(page, "--k")}`);
  await shot(page, `${w}-3-keys`);
  await glide(page, [0.3, 0.95], [0.6, 0.95]); await page.waitForTimeout(900);
  check(`${w} bottom edge`, (await scene(page)) === "tracks", await page.textContent(".player strong"));
  await shot(page, `${w}-4-tracks`);
  const b = await page.locator("#pad").boundingBox();
  await page.mouse.dblclick(b.x + 14, b.y + 14); await page.waitForTimeout(1100);
  check(`${w} top-left double tap`, (await scene(page)) === "mission");
  await shot(page, `${w}-5-mission`);
  await page.mouse.dblclick(b.x + b.width - 14, b.y + 14); await page.waitForTimeout(1100);
  check(`${w} top-right double tap`, (await scene(page)) === "mute");
  await shot(page, `${w}-6-mute`);
  // an inward swipe, and a slide in the middle, must do nothing
  const before = [await v(page, "--v"), await v(page, "--b")].join();
  await glide(page, [0.97, 0.5], [0.6, 0.52]); await glide(page, [0.5, 0.7], [0.5, 0.3]);
  check(`${w} middle and inward swipes ignored`, before === [await v(page, "--v"), await v(page, "--b")].join());
  if (w === 1440) {
    await page.locator(".edge.right").focus();
    await page.keyboard.press("Home"); await page.keyboard.press("ArrowUp"); await page.keyboard.press("ArrowUp");
    check("keyboard slider", (await v(page, "--v")) === "2", await page.locator(".edge.right").getAttribute("aria-valuetext"));
    await page.locator(".corner.top-left").first().focus(); await page.keyboard.press("Enter"); await page.waitForTimeout(300);
    check("keyboard corner", (await scene(page)) === "mission");
    for (const id of ["gestures", "apps", "corners", "windows", "cost", "film", "feel", "install"]) {
      await page.locator(`#${id}`).scrollIntoViewIfNeeded(); await page.waitForTimeout(250);
      await page.locator(`#${id}`).screenshot({ path: `${out}/s-${id}.jpg`, type: "jpeg", quality: 80 });
    }
    await page.locator("footer").scrollIntoViewIfNeeded(); await page.waitForTimeout(1500);
    await page.locator("footer").screenshot({ path: `${out}/s-footer.jpg`, type: "jpeg", quality: 80 });
    // follow
    await page.locator("#longpad").scrollIntoViewIfNeeded(); await page.waitForTimeout(400);
    await glide(page, [0.3, 0.2], [0.55, 0.2], 20, "#longpad");
    check("tabs move", (await page.textContent(".sheet b")) !== "bezel", await page.textContent(".sheet b"));
    for (const f of ["zoom", "seek", "backlight"]) {
      await page.locator(`input[value=${f}]`).check({ force: true });
      await glide(page, [0.2, 0.2], [0.6, 0.2], 20, "#longpad"); await page.waitForTimeout(350);
      await page.locator("#apps").screenshot({ path: `${out}/f-${f}.jpg`, type: "jpeg", quality: 78 });
    }
    // corners: each action
    await page.locator("#cornerpad").scrollIntoViewIfNeeded(); await page.waitForTimeout(400);
    for (const a of ["missionControl", "muteMic", "switchOutput", "appWindows", "showDesktop", "spotlight", "screenshot", "lockScreen", "openLink"]) {
      await page.locator(`input[value=${a}]`).check({ force: true });
      const c = await page.locator("#cornerpad").boundingBox();
      await page.mouse.dblclick(c.x + 16, c.y + 16); await page.waitForTimeout(750);
      await page.locator(".mini").screenshot({ path: `${out}/c-${a}.jpg`, type: "jpeg", quality: 78 });
      await page.waitForTimeout(500);
      if (["missionControl", "appWindows", "showDesktop", "spotlight", "screenshot", "lockScreen"].includes(a)) { await page.mouse.dblclick(c.x + 16, c.y + 16); await page.waitForTimeout(500); }
    }
    // snap
    await page.locator(".displays").scrollIntoViewIfNeeded(); await page.waitForTimeout(300);
    const drag = async (dx, dy) => { const t = await page.locator(".snapwin header").boundingBox(); const x = t.x + t.width / 2, y = t.y + 15; await page.mouse.move(x, y); await page.mouse.down(); await page.mouse.move(x + dx, y + dy, { steps: 6 }); await page.locator(".displays").screenshot({ path: `${out}/w-drag.jpg`, type: "jpeg", quality: 78 }); await page.mouse.up(); await page.waitForTimeout(450); return page.textContent(".where"); };
    log("snap left:", await drag(-60, 0)); log("snap left again:", await drag(-60, 0)); log("snap up:", await drag(0, -60)); log("snap throw:", await drag(140, 0));
    await page.locator(".displays").screenshot({ path: `${out}/w-thrown.jpg`, type: "jpeg", quality: 78 });
    await page.locator(".sound").click(); await page.waitForTimeout(300);
    check("sound button", (await page.locator(".sound").getAttribute("aria-pressed")) === "true");
    log("release:", await page.textContent("[data-release]"), await page.getAttribute("[data-download]", "href"));
  }
  await context.close();
}
// ---- phones and tablets
const phones = kind === "chromium" ? [[390, 664], [320, 568], [820, 1100]] : [[390, 664]];
for (const [w, h] of phones) {
  const { page, context } = await open(w, h, { touch: true, dpr: w === 390 ? 2 : 1 });
  await page.waitForTimeout(500);
  await shot(page, `${w}-0-idle`);
  const drag = (edge, a, b) => page.evaluate(([a, b]) => new Promise((done) => {
    const pad = document.querySelector("#pad"), r = pad.getBoundingClientRect();
    const send = (type, [u, v]) => { const x = r.left + u * r.width, y = r.top + v * r.height; (type === "pointerdown" ? document.elementFromPoint(x, y) : pad).dispatchEvent(new PointerEvent(type, { bubbles: true, cancelable: true, pointerId: 7, pointerType: "touch", isPrimary: true, clientX: x, clientY: y })); };
    send("pointerdown", a); let i = 0;
    const t = setInterval(() => { i++; const k = i / 14; send("pointermove", [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k]); if (i === 14) { clearInterval(t); send("pointerup", b); done(); } }, 16);
  }), [a, b]);
  for (const [name, a, b] of [["volume", [.95, .8], [.95, .3]], ["brightness", [.05, .8], [.05, .5]], ["keys", [.3, .06], [.6, .06]], ["tracks", [.3, .95], [.7, .95]]]) {
    await drag(name, a, b); await page.waitForTimeout(850);
    check(`${w} touch ${name}`, (await scene(page)) === name);
    await shot(page, `${w}-${name}`);
  }
  if (w === 390 && kind !== "firefox") {
    const b = await page.locator("#pad").boundingBox();
    await page.touchscreen.tap(b.x + b.width - 16, b.y + 16); await page.touchscreen.tap(b.x + b.width - 16, b.y + 16); await page.waitForTimeout(900);
    check("390 real double tap mutes", (await scene(page)) === "mute");
    await shot(page, `390-mute`);
  }
  await page.screenshot({ path: `${out}/${w}-full.jpg`, type: "jpeg", quality: 70, fullPage: true });
  await context.close();
}
// ---- no sideways scroll
for (const w of kind === "chromium" ? [320, 360, 390, 430, 600, 768, 899, 900, 1024, 1280, 1440, 1728, 1920] : [320, 390, 768, 900, 1440]) {
  const { page, context } = await open(w, 800);
  const wide = await page.evaluate(() => ({ s: document.scrollingElement.scrollWidth, c: document.documentElement.clientWidth, over: [...document.querySelectorAll("main h2,main h3,main p,main a,main dt,main dd,main label,main li,footer *")].filter((e) => { const r = e.getBoundingClientRect(); return r.width && r.right > document.documentElement.clientWidth + 1 && !e.closest(".stage,.reel,.front,.mini,.displays"); }).map((e) => (e.className?.baseVal ?? e.className) + ":" + e.textContent.slice(0, 24)).slice(0, 4) }));
  check(`no sideways scroll at ${w}`, wide.s <= wide.c && !wide.over.length, JSON.stringify(wide));
  await context.close();
}
if (kind === "chromium") {
  // weight, first paint, and how heavy the demo is on a slowed-down processor
  const { page, context } = await open(1440, 900);
  const cdp = await context.newCDPSession(page);
  const weight = await page.evaluate(() => performance.getEntriesByType("resource").reduce((s, r) => s + r.transferSize, 0) + performance.getEntriesByType("navigation")[0].transferSize);
  log("first load bytes", weight, "requests", await page.evaluate(() => performance.getEntriesByType("resource").length));
  await cdp.send("Emulation.setCPUThrottlingRate", { rate: 6 });
  const fps = await page.evaluate(() => new Promise((done) => { const t = []; let last = performance.now(); const end = last + 9000; const f = (now) => { t.push(now - last); last = now; now < end ? requestAnimationFrame(f) : (t.sort((a, b) => a - b), done({ frames: t.length, median: t[t.length >> 1], p95: t[Math.floor(t.length * .95)], worst: t.at(-1) })); }; requestAnimationFrame(f); }));
  log("demo at 6x slowdown", JSON.stringify(fps));
  await context.close();
  const calm = await open(1440, 900, { reduced: true });
  await calm.page.waitForTimeout(3000);
  check("reduced motion: demo stays still", (await scene(calm.page)) === "idle");
  await calm.context.close();
  // a clip
  const clip = await open(1280, 720, { video: true });
  await clip.page.waitForTimeout(16500);
  await clip.context.close();
}
await browser.close();
writeFileSync(`${out}/report.txt`, report.join("\n"));
