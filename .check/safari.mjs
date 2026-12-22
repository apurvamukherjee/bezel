import { Builder, Origin } from "selenium-webdriver";
import { mkdirSync, writeFileSync } from "node:fs";
mkdirSync("out/mac", { recursive: true });
const report = []; const log = (...a) => { report.push(a.join(" ")); console.log(...a); };
const d = await new Builder().forBrowser("safari").build();
try {
  await d.manage().window().setRect({ width: 1440, height: 900, x: 0, y: 0 });
  await d.get("http://localhost:8123/bezel/"); await d.sleep(900);
  const shot = async (n) => writeFileSync(`out/mac/safari-${n}.png`, Buffer.from(await d.takeScreenshot(), "base64"));
  log("agent", await d.executeScript("return navigator.userAgent"));
  await shot("0-idle");
  const box = await d.executeScript("const r=document.querySelector('#pad').getBoundingClientRect();return [r.x,r.y,r.width,r.height]");
  const at = (u, v) => ({ origin: Origin.VIEWPORT, x: Math.round(box[0] + u * box[2]), y: Math.round(box[1] + v * box[3]), duration: 90 });
  const glide = async (a, b) => { const act = d.actions({ async: true }).move(at(.5, .5)).move(at(...a)); for (let i = 1; i <= 8; i++) act.move(at(a[0] + (b[0] - a[0]) * i / 8, a[1] + (b[1] - a[1]) * i / 8)); await act.perform(); await d.sleep(900); };
  const scene = () => d.executeScript("const s=document.querySelector('.stage');return s.dataset.scene+' v'+s.style.getPropertyValue('--v')+' b'+s.style.getPropertyValue('--b')+' k'+s.style.getPropertyValue('--k')");
  for (const [n, a, b] of [["1-volume", [.95, .8], [.95, .35]], ["2-brightness", [.05, .8], [.05, .6]], ["3-keys", [.3, .06], [.5, .06]], ["4-tracks", [.3, .95], [.65, .95]]]) { await glide(a, b); log(n, await scene()); await shot(n); }
  await d.actions({ async: true }).move(at(.03, .05)).doubleClick().perform(); await d.sleep(1000); log("double tap", await scene()); await shot("5-mission");
  for (const id of ["gestures", "apps", "corners", "windows", "cost", "film", "feel", "install"]) { await d.executeScript(`document.documentElement.style.scrollBehavior='auto';document.querySelector('#${id}').scrollIntoView()`); await d.sleep(500); await shot(`s-${id}`); }
  await d.executeScript("scrollTo(0,1e6)"); await d.sleep(1600); await shot("s-footer");
  log("sideways", await d.executeScript("return document.scrollingElement.scrollWidth+' of '+document.documentElement.clientWidth"));
} catch (e) { log("FAIL", e.message); } finally { await d.quit(); writeFileSync("out/mac/report.txt", report.join("\n")); }
