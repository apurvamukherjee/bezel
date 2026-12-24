// The opening on an iPhone-sized WebKit, moment by moment, on the live site and on a fresh build.
import playwright from "playwright";
import { mkdirSync, writeFileSync } from "node:fs";
mkdirSync("out", { recursive: true });
const report = []; const log = (...a) => { report.push(a.join(" ")); console.log(...a); };
for (const [name, base] of [["live", "https://bezel-liard.vercel.app/"], ["new", "http://localhost:8123/bezel/"]]) {
  for (const [size, o] of [["phone", { viewport: { width: 390, height: 664 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true }], ["max", { viewport: { width: 430, height: 740 }, deviceScaleFactor: 3, hasTouch: true, isMobile: true }], ["side", { viewport: { width: 844, height: 390 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true }], ["mac", { viewport: { width: 1440, height: 820 }, deviceScaleFactor: 2 }]]) {
    const b = await playwright.webkit.launch(); const page = await (await b.newContext(o)).newPage();
    await page.goto(base, { waitUntil: "load" });
    for (const t of [0, 400, 1500]) {
      await page.waitForTimeout(t);
      const m = await page.evaluate(() => { const l = document.querySelector(".laptop"), s = document.querySelector(".space"), c = document.querySelector(".screen"); const r = c.getBoundingClientRect(), q = l.getBoundingClientRect(); return { s: l.style.getPropertyValue("--s"), space: getComputedStyle(s).transform.slice(0, 34), laptop: [q.left, q.width].map(Math.round).join(), screen: [r.left, r.width].map(Math.round).join() }; });
      log(name, size, "+" + t, JSON.stringify(m));
      await page.screenshot({ path: `out/${name}-${size}-${t}.jpg`, type: "jpeg", quality: 82 });
    }
    if (size === "phone") { await page.setViewportSize({ width: 844, height: 390 }); await page.waitForTimeout(900); await page.screenshot({ path: `out/${name}-turned.jpg`, type: "jpeg", quality: 82 }); }
    await b.close();
  }
}
writeFileSync("out/report.txt", report.join("\n"));
