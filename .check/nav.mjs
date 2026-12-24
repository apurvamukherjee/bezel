// What scrolls behind the menu, on the live site and on a fresh build, cut to the top of the window.
import playwright from "playwright";
import { mkdirSync } from "node:fs";
mkdirSync("out", { recursive: true });
const kind = process.argv[2];
const spots = [["corners", ".corners p, #corners p"], ["snap", "#snap p"], ["details", "#more h2, .more h2"], ["card", "#more article p, .more article p"], ["install", "#install li"], ["questions", ".questions summary, #questions summary"]];
const b = await playwright[kind].launch();
for (const [name, base] of [["old", "https://bezel-liard.vercel.app/"], ["new", "http://localhost:8123/bezel/"]]) for (const [size, w, h, dpr, touch] of [["mac", 1440, 820, 2, false], ["phone", 390, 664, 2, true]]) {
  const c = await b.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: dpr, ...(touch && kind !== "firefox" ? { hasTouch: true, isMobile: true } : {}) }); const page = await c.newPage();
  await page.goto(base, { waitUntil: "load" }); await page.waitForTimeout(900);
  console.log(name, size, await page.evaluate(() => { const s = getComputedStyle(document.querySelector(".pill")); return s.backdropFilter ?? s.webkitBackdropFilter; }));
  for (const [spot, selector] of spots) {
    const found = await page.evaluate((s) => { const el = document.querySelector(s); if (!el) return false; const r = el.getBoundingClientRect(); scrollTo({ top: r.top + scrollY + Math.min(r.height / 2, 40) - 40, behavior: "instant" }); return true; }, selector);
    if (!found) { console.log("no", spot); continue; }
    await page.waitForTimeout(700);
    await page.screenshot({ path: `out/${spot}-${size}-${name}.jpg`, type: "jpeg", quality: 88, clip: { x: size === "mac" ? 300 : 0, y: 0, width: size === "mac" ? 840 : 390, height: 110 } });
  }
  if (name === "new" && size === "mac") { const box = await page.evaluate(() => { const r = document.querySelector("#corners").getBoundingClientRect(); return [r.top + scrollY, r.height]; }); await page.evaluate((y) => scrollTo({ top: y, behavior: "instant" }), box[0] + 0.5 * box[1] - 410); await page.waitForTimeout(1200); await page.screenshot({ path: "out/corners-full.jpg", type: "jpeg", quality: 88 }); }
  await c.close();
}
await b.close();
