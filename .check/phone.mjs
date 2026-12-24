// The opening in WebKit on a fresh build: as it comes, and with every frame callback held back.
import playwright from "playwright";
import { mkdirSync, writeFileSync } from "node:fs";
mkdirSync("out", { recursive: true });
const n = process.argv[2]; const report = []; let bad = 0;
const sizes = { phone: [390, 664, 2, true], side: [844, 390, 2, true], mac: [1440, 820, 1, false] };
for (const held of [false, true]) for (const [size, [width, height, dpr, touch]] of Object.entries(sizes)) {
  const b = await playwright.webkit.launch(); const page = await (await b.newContext({ viewport: { width, height }, deviceScaleFactor: dpr, hasTouch: touch, isMobile: touch })).newPage();
  if (held) await page.addInitScript(() => { window.requestAnimationFrame = () => 1; window.ResizeObserver = class { observe() {} disconnect() {} }; });
  await page.goto("http://localhost:8123/bezel/", { waitUntil: "load" }); await page.waitForTimeout(1300);
  const [laptop, screen, words] = await page.evaluate(() => [...[".laptop", ".screen"].map((s) => { const { left, width } = document.querySelector(s).getBoundingClientRect(); return [left, width]; }), document.querySelector(".stage .caption").innerText]);
  const at = (screen[0] - laptop[0]) / laptop[1], wide = screen[1] / laptop[1];
  const ok = Math.abs(at - 0.176) < 0.01 && Math.abs(wide - 0.796) < 0.01; bad += !ok;
  report.push(`${ok ? "ok  " : "FAIL"} run ${n} ${size} ${held ? "held" : "plain"} screen at ${at.toFixed(3)} wide ${wide.toFixed(3)} "${words.replace(/\n/g, " / ")}"`); console.log(report.at(-1));
  await page.screenshot({ path: `out/${size}-${held ? "held" : "plain"}.jpg`, type: "jpeg", quality: 82 });
  await b.close();
}
writeFileSync("out/report.txt", report.join("\n") + "\n"); process.exitCode = bad ? 1 : 0;
